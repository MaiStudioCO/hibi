import Foundation
import Observation

/// Opt-in "search by meaning": EmbeddingGemma 2 runs on this Mac (llama.cpp), and every
/// day gets a few vectors stored in ~/Library/Application Support/Hibi/Index. A search
/// then finds days that are about the same thing, in Turkish or English, even with other words.
@MainActor
@Observable
final class MeaningSearch {
    enum State: Equatable {
        case off
        case needsDownload
        case downloading(Double)
        case preparing
        case indexing(Int, Int)
        case ready
        case failed(String)
    }

    struct Result: Identifiable {
        var id: String { key }
        let key: String
        let blockID: UUID?
        let kind: BlockKind?
        let text: String
        let score: Float
    }

    static let modelURL = URL(string: "https://huggingface.co/ggml-org/embeddinggemma-2-GGUF/resolve/main/embeddinggemma-2-Q8_0.gguf")!
    static let modelSize: Int64 = 309_855_456
    static var modelFile: URL { Transcriber.modelsDir.appendingPathComponent("embeddinggemma-2-Q8_0.gguf") }
    static var indexFile: URL {
        JournalStore.supportDir.appendingPathComponent("Index", isDirectory: true).appendingPathComponent("meaning.plist")
    }

    private(set) var state: State = .off
    /// Days with vectors; shown in Settings.
    private(set) var indexedDays = 0

    var enabled: Bool {
        didSet {
            guard enabled != oldValue else { return }
            UserDefaults.standard.set(enabled, forKey: "meaningSearchEnabled")
            if enabled { start() } else { stop() }
        }
    }

    @ObservationIgnored weak var store: JournalStore?
    @ObservationIgnored private var embedder: Embedder?
    @ObservationIgnored private var vectors: [String: [[Float]]] = [:]
    @ObservationIgnored private var hashes: [String: String] = [:]
    @ObservationIgnored private var indexLoaded = false
    @ObservationIgnored private var setupTask: Task<Void, Never>?
    @ObservationIgnored private var refreshing = false
    @ObservationIgnored private var refreshAgain = false
    @ObservationIgnored private var changeTimer: Timer?
    @ObservationIgnored private var unloadTimer: Timer?

    init() {
        enabled = UserDefaults.standard.bool(forKey: "meaningSearchEnabled")
        state = enabled ? (Self.isDownloaded ? .preparing : .needsDownload) : .off
    }

    static var isDownloaded: Bool {
        let size = (try? modelFile.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        return size == modelSize
    }

    var isReady: Bool {
        switch state {
        case .ready, .indexing: return true
        default: return false
        }
    }

    // MARK: Lifecycle

    /// Downloads (if needed) and loads the model, then indexes whatever changed.
    func start() {
        guard enabled else { return }
        setupTask?.cancel()
        setupTask = Task { await self.prepare() }
    }

    private func stop() {
        setupTask?.cancel()
        changeTimer?.invalidate()
        unload()
        state = .off
    }

    /// Frees the model; must run before the app quits (see Embedder.close()).
    func shutdown() {
        setupTask?.cancel()
        unload()
    }

    func deleteModel() {
        shutdown()
        try? FileManager.default.removeItem(at: Self.modelFile)
        try? FileManager.default.removeItem(at: Self.indexFile.deletingLastPathComponent())
        vectors = [:]
        hashes = [:]
        indexedDays = 0
        state = enabled ? .needsDownload : .off
    }

    private func prepare() async {
        do {
            if !Self.isDownloaded {
                state = .downloading(0)
                try await ModelDownloader.downloadFile(Self.modelURL, size: Self.modelSize, to: Self.modelFile) { f in
                    Task { @MainActor in
                        if case .downloading(let old) = self.state, f - old >= 0.002 || f >= 1 { self.state = .downloading(f) }
                    }
                }
                try Task.checkCancellation()
            }
            if !indexLoaded {
                state = .preparing
                await loadIndex()
            }
            _ = try await loadedEmbedder()
            state = .ready
            refresh()
        } catch is CancellationError {
            return
        } catch {
            state = .failed((error as NSError).domain == NSURLErrorDomain
                            ? "The model couldn’t be downloaded. Check the internet connection and try again."
                            : error.localizedDescription)
        }
    }

    private func loadedEmbedder() async throws -> Embedder {
        if let embedder { return embedder }
        let path = Self.modelFile.path
        let e = try await Task.detached(priority: .userInitiated) { try Embedder(modelPath: path) }.value
        if let embedder { e.close(); return embedder } // another caller won the race
        embedder = e
        return e
    }

    private func unload() {
        unloadTimer?.invalidate()
        embedder?.close()
        embedder = nil
    }

    /// Frees the model's memory after a quiet spell; it loads again in under a second.
    private func scheduleUnload() {
        unloadTimer?.invalidate()
        let t = Timer(timeInterval: 300, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.refreshing else { return }
                self.embedder?.close()
                self.embedder = nil
            }
        }
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
        unloadTimer = t
    }

    // MARK: Index

    /// Called after a day is saved or deleted; indexing waits for a pause in writing.
    func noteChanged() {
        guard enabled, isReady else { return }
        changeTimer?.invalidate()
        // Re-indexing runs the model, so wait until she has stopped writing for a while.
        let t = Timer(timeInterval: 20, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        t.tolerance = 5
        RunLoop.main.add(t, forMode: .common)
        changeTimer = t
    }

    /// Embeds days that are new or changed and forgets deleted ones.
    func refresh() {
        guard enabled, isReady, let store else { return }
        if refreshing { refreshAgain = true; return }
        refreshing = true
        Task {
            defer {
                refreshing = false
                if case .indexing = state { state = .ready }
                scheduleUnload()
            }
            repeat {
                refreshAgain = false
                let entries = store.writtenEntries
                let live = Set(entries.map(\.id))
                var changed = false
                for key in vectors.keys where !live.contains(key) {
                    vectors[key] = nil
                    hashes[key] = nil
                    changed = true
                }
                var work: [(entry: Entry, chunks: [MeaningChunk], hash: String)] = []
                for e in entries {
                    let c = MeaningIndex.chunks(for: e)
                    let h = MeaningIndex.fingerprint(e, c)
                    if hashes[e.id] != h { work.append((e, c, h)) }
                }
                let showProgress = work.count >= 3
                for (i, w) in work.enumerated() {
                    guard enabled, isReady else { return }
                    if showProgress { state = .indexing(i, work.count) }
                    let title = w.entry.title
                    do {
                        let e = try await loadedEmbedder()
                        let texts = w.chunks.map(\.text)
                        let vs = try await Task.detached(priority: .utility) {
                            try texts.map { try e.embed($0, as: .document(title: title)) }
                        }.value
                        vectors[w.entry.id] = vs.isEmpty ? nil : vs
                        hashes[w.entry.id] = w.hash
                        changed = true
                    } catch EmbedderError.closed {
                        return
                    } catch {
                        NSLog("Hibi: couldn't index \(w.entry.id): \(error)")
                    }
                    if (i + 1) % 25 == 0 { await saveIndex() }
                }
                if changed { await saveIndex() }
                indexedDays = vectors.count
            } while refreshAgain
        }
    }

    private func loadIndex() async {
        let url = Self.indexFile
        let file = await Task.detached(priority: .userInitiated) { () -> MeaningIndex.File? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? PropertyListDecoder().decode(MeaningIndex.File.self, from: data)
        }.value
        if let file, file.model == MeaningIndex.modelID, file.dims == Embedder.dimensions {
            for (key, item) in file.items {
                vectors[key] = MeaningIndex.unpack(item.vectors, dims: file.dims)
                hashes[key] = item.hash
            }
        }
        indexedDays = vectors.count
        indexLoaded = true
    }

    private func saveIndex() async {
        var items: [String: MeaningIndex.Item] = [:]
        for (key, vs) in vectors { items[key] = MeaningIndex.Item(hash: hashes[key] ?? "", vectors: MeaningIndex.pack(vs)) }
        let file = MeaningIndex.File(model: MeaningIndex.modelID, dims: Embedder.dimensions, items: items)
        let url = Self.indexFile
        await Task.detached(priority: .utility) {
            let enc = PropertyListEncoder()
            enc.outputFormat = .binary
            guard let data = try? enc.encode(file) else { return }
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }.value
    }

    // MARK: Searching

    func search(_ query: String) async -> [Result] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard enabled, isReady, q.count >= 2, let store, !vectors.isEmpty else { return [] }
        do {
            let e = try await loadedEmbedder()
            let qv = try await Task.detached(priority: .userInitiated) { try e.embed(q, as: .query) }.value
            scheduleUnload()
            return MeaningIndex.rank(qv, vectors).compactMap { hit in
                let chunks = MeaningIndex.chunks(for: store.entry(hit.key))
                guard hit.chunk < chunks.count else { return nil }
                let c = chunks[hit.chunk]
                return Result(key: hit.key, blockID: c.blockID, kind: c.kind, text: c.text, score: hit.score)
            }
        } catch {
            return []
        }
    }
}
