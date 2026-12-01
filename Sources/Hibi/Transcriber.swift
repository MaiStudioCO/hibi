import Foundation
import Observation
import WhisperKit

/// Turns voice notes into text on this Mac with Whisper (via WhisperKit / Core ML).
/// The model is downloaded once into ~/Library/Application Support/Hibi/Models;
/// recordings never leave the Mac. Whisper detects the language of each note
/// (Turkish, English, …) by itself.
@MainActor
@Observable
final class Transcriber {
    enum ModelChoice: String, CaseIterable, Identifiable {
        case accurate, small
        var id: String { rawValue }
        var variant: String {
            switch self {
            case .accurate: return "openai_whisper-large-v3-v20240930_turbo_632MB"
            case .small: return "openai_whisper-small_216MB"
            }
        }
        var tokenizerRepo: String {
            switch self {
            case .accurate: return "openai/whisper-large-v3"
            case .small: return "openai/whisper-small"
            }
        }
        var label: String {
            switch self {
            case .accurate: return "Most accurate · 646 MB"
            case .small: return "Smaller · 216 MB"
            }
        }
        static var recommended: ModelChoice {
            var sys = utsname()
            uname(&sys)
            let machine = withUnsafeBytes(of: &sys.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return machine.hasPrefix("arm64") ? .accurate : .small
        }
    }

    enum State: Equatable {
        case off
        case needsDownload
        case downloading(Double)
        case preparing       // loading / first-time Core ML specialisation
        case ready
        case failed(String)
    }

    private(set) var state: State = .off
    /// Voice notes queued or being transcribed right now.
    private(set) var active: Set<UUID> = []
    private(set) var current: UUID?

    var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "transcribeEnabled")
            if enabled { start() } else { stop() }
        }
    }

    var choice: ModelChoice {
        didSet {
            guard choice != oldValue else { return }
            UserDefaults.standard.set(choice.rawValue, forKey: "transcribeModel")
            kit = nil
            if enabled { start() }
        }
    }

    @ObservationIgnored weak var store: JournalStore?
    @ObservationIgnored private var kit: WhisperKit?
    @ObservationIgnored private var queue: [(key: String, id: UUID)] = []
    @ObservationIgnored private var working = false
    @ObservationIgnored private var setupTask: Task<Void, Never>?
    @ObservationIgnored private var unloadTimer: Timer?

    static var modelsDir: URL { JournalStore.supportDir.appendingPathComponent("Models", isDirectory: true) }

    init() {
        enabled = UserDefaults.standard.bool(forKey: "transcribeEnabled")
        choice = ModelChoice(rawValue: UserDefaults.standard.string(forKey: "transcribeModel") ?? "") ?? .recommended
        state = enabled ? (modelFolder == nil ? .needsDownload : .preparing) : .off
    }

    // MARK: Model files

    private var modelLocation: URL { Self.modelsDir.appendingPathComponent(choice.variant, isDirectory: true) }

    /// Where the downloaded model lives, if it's complete.
    var modelFolder: URL? {
        let url = modelLocation
        let needed = ["AudioEncoder.mlmodelc", "TextDecoder.mlmodelc", "MelSpectrogram.mlmodelc",
                      "tokenizer.json", ModelDownloader.completeMarker]
        let ok = needed.allSatisfy { FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path) }
        return ok ? url : nil
    }

    var downloadedSize: String? {
        guard let f = modelFolder else { return nil }
        let bytes = (FileManager.default.enumerator(at: f, includingPropertiesForKeys: [.fileSizeKey])?
            .compactMap { ($0 as? URL).flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize } }
            .reduce(0, +)) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    func deleteModel() {
        kit = nil
        try? FileManager.default.removeItem(at: modelLocation)
        state = enabled ? .needsDownload : .off
    }

    // MARK: Lifecycle

    /// Downloads (if needed) and loads the model, then works through anything waiting.
    func start() {
        guard enabled else { return }
        setupTask?.cancel()
        setupTask = Task { await self.prepare() }
    }

    private func stop() {
        setupTask?.cancel()
        queue.removeAll()
        active.removeAll()
        kit = nil
        state = .off
    }

    private func prepare() async {
        do {
            var folder = modelFolder
            let justDownloaded = folder == nil
            if folder == nil {
                state = .downloading(0)
                try FileManager.default.createDirectory(at: Self.modelsDir, withIntermediateDirectories: true)
                let dest = modelLocation
                try await ModelDownloader.download(variant: choice.variant, tokenizerRepo: choice.tokenizerRepo, to: dest) { f in
                    Task { @MainActor in
                        if case .downloading(let old) = self.state, f - old >= 0.002 || f >= 1 { self.state = .downloading(f) }
                    }
                }
                try Task.checkCancellation()
                folder = modelFolder
            }
            guard let folder else { throw WhisperError.modelsUnavailable("The model download didn’t finish.") }
            if justDownloaded {
                // The first load compiles the model for this Mac (slow, once); do it now, while she's waiting.
                try await load(folder)
                scheduleUnload()
            }
            // Otherwise the model stays on disk until a voice note needs it (work() loads it),
            // so an idle Hibi doesn't hold Whisper in memory.
            state = .ready
            enqueueBacklog()
        } catch is CancellationError {
            return
        } catch {
            state = .failed(Self.friendly(error))
        }
    }

    private func load(_ folder: URL) async throws {
        if kit != nil { return }
        state = .preparing
        // The tokenizer was downloaded into the model folder, so loading works fully offline.
        let config = WhisperKitConfig(downloadBase: Self.modelsDir, modelFolder: folder.path,
                                      tokenizerFolder: folder, verbose: false, logLevel: .error,
                                      prewarm: true, load: true, download: false)
        kit = try await WhisperKit(config)
    }

    private static func friendly(_ error: Error) -> String {
        let s = (error as NSError).localizedDescription
        if (error as NSError).domain == NSURLErrorDomain {
            return "The model couldn’t be downloaded. Check the internet connection and try again."
        }
        return s
    }

    // MARK: Queue

    func enqueue(_ key: String, _ id: UUID) {
        guard enabled, !active.contains(id) else { return }
        active.insert(id)
        queue.append((key, id))
        Task { await self.work() }
    }

    /// Voice notes recorded before transcription was turned on.
    var backlogCount: Int {
        store?.entries.values.reduce(0) { n, e in
            n + e.blocks.filter { $0.kind == .voice && $0.file != nil && $0.transcript == nil }.count
        } ?? 0
    }

    func enqueueBacklog() {
        guard let store else { return }
        for e in store.entries.values.sorted(by: { $0.id > $1.id }) {
            for b in e.blocks where b.kind == .voice && b.file != nil && b.transcript == nil {
                enqueue(e.id, b.id)
            }
        }
    }

    private func work() async {
        guard !working else { return }
        working = true
        defer { working = false; current = nil; scheduleUnload() }
        while let next = queue.first {
            if state == .off { break }
            if kit == nil {
                guard let folder = modelFolder else { return } // waits for the download; prepare() re-queues
                do { try await load(folder); state = .ready } catch { state = .failed(Self.friendly(error)); return }
            }
            queue.removeFirst()
            current = next.id
            await transcribe(next.key, next.id)
            active.remove(next.id)
        }
    }

    private func transcribe(_ key: String, _ id: UUID) async {
        guard let store, let kit,
              let block = store.entry(key).blocks.first(where: { $0.id == id }), let file = block.file else { return }
        let url = store.mediaURL(file, in: key)
        let options = DecodingOptions(task: .transcribe, language: nil, temperatureFallbackCount: 3,
                                      detectLanguage: true, skipSpecialTokens: true, withoutTimestamps: true,
                                      chunkingStrategy: .vad)
        do {
            let results = try await kit.transcribe(audioPath: url.path, decodeOptions: options)
            let text = Self.clean(results.map(\.text).joined(separator: " "))
            let language = results.first?.language
            store.updateBlock(key, id) { b in
                b.transcript = text
                b.transcriptLanguage = language
            }
        } catch {
            NSLog("Hibi: transcription failed for \(file): \(error)")
        }
    }

    /// Tidies Whisper's output and drops its well-known hallucinations on silence.
    nonisolated static func clean(_ raw: String) -> String {
        var t = raw
        let junk = ["Altyazı M.K.", "Altyazı M.K", "[Müzik]", "[MÜZİK]", "[Music]", "(Music)", "[BLANK_AUDIO]",
                    "Abone olmayı unutmayın.", "İzlediğiniz için teşekkürler."]
        for j in junk { t = t.replacingOccurrences(of: j, with: "") }
        t = t.replacingOccurrences(of: #"<\|[^|]*\|>"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Frees the model's memory after a quiet spell; it loads again in a few seconds when needed.
    private func scheduleUnload() {
        unloadTimer?.invalidate()
        let t = Timer(timeInterval: 300, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.working, self.queue.isEmpty else { return }
                self.kit = nil
            }
        }
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
        unloadTimer = t
    }

    static func languageName(_ code: String?) -> String? {
        guard let code, !code.isEmpty else { return nil }
        return Locale(identifier: "en_GB").localizedString(forLanguageCode: code)
    }
}
