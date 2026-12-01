import Foundation
import AppKit
import Observation

/// Everything stays on this Mac, as plain files:
///   ~/Library/Application Support/Hibi/Journal/2026/11/2026-11-30/entry.json
///   …/2026-11-30/photo-<id>.jpg, voice-<id>.m4a, sketch-<id>.png
@MainActor
@Observable
final class JournalStore {
    private(set) var entries: [String: Entry] = [:]
    private(set) var lastSaved: Date?

    static let supportDir: URL = {
        // HIBI_DATA_DIR lets development builds use a separate, throwaway journal.
        if let custom = ProcessInfo.processInfo.environment["HIBI_DATA_DIR"], !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Hibi", isDirectory: true)
    }()
    static var journalDir: URL { supportDir.appendingPathComponent("Journal", isDirectory: true) }

    /// Called with a day's key after it is saved or deleted (search by meaning re-indexes it).
    @ObservationIgnored var onChange: ((String) -> Void)?
    @ObservationIgnored private var pendingSaves: [String: DispatchWorkItem] = [:]
    @ObservationIgnored private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    @ObservationIgnored private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    init() {
        try? FileManager.default.createDirectory(at: Self.journalDir, withIntermediateDirectories: true)
        reload()
    }

    // MARK: Loading

    func reload() {
        var loaded: [String: Entry] = [:]
        let fm = FileManager.default
        if let e = fm.enumerator(at: Self.journalDir, includingPropertiesForKeys: nil) {
            for case let url as URL in e where url.lastPathComponent == "entry.json" {
                if let data = try? Data(contentsOf: url), let entry = try? decoder.decode(Entry.self, from: data) {
                    loaded[entry.id] = entry
                }
            }
        }
        entries = loaded
    }

    // MARK: Paths

    func folder(for key: String) -> URL {
        let parts = key.split(separator: "-")
        let y = parts.count > 0 ? String(parts[0]) : "0000"
        let m = parts.count > 1 ? String(parts[1]) : "00"
        return Self.journalDir
            .appendingPathComponent(y, isDirectory: true)
            .appendingPathComponent(m, isDirectory: true)
            .appendingPathComponent(key, isDirectory: true)
    }

    func mediaURL(_ file: String, in key: String) -> URL {
        folder(for: key).appendingPathComponent(file)
    }

    // MARK: Reading

    func entry(_ key: String) -> Entry {
        entries[key] ?? Entry(id: key)
    }

    /// Days that have something on them, newest first.
    var writtenEntries: [Entry] {
        entries.values.filter(\.hasContent).sorted { $0.id > $1.id }
    }

    func isWritten(_ key: String) -> Bool { entries[key]?.hasContent ?? false }

    // MARK: Writing

    func update(_ key: String, _ change: (inout Entry) -> Void) {
        var e = entries[key] ?? Entry(id: key)
        change(&e)
        e.modified = Date()
        entries[key] = e
        scheduleSave(key)
    }

    func updateBlock(_ key: String, _ id: UUID, _ change: (inout Block) -> Void) {
        update(key) { e in
            if let i = e.blocks.firstIndex(where: { $0.id == id }) { change(&e.blocks[i]) }
        }
    }

    /// Appends a block, keeping a trailing (possibly empty) writing block so the page can always be continued.
    func append(_ block: Block, to key: String) {
        update(key) { e in
            if let last = e.blocks.last, last.kind == .text, last.isEmpty {
                e.blocks.removeLast()
            }
            e.blocks.append(block)
            if block.kind != .text { e.blocks.append(Block(kind: .text)) }
        }
    }

    /// Adds a line of writing (from the menu bar) to the end of a day.
    func appendLine(_ line: String, to key: String) {
        update(key) { e in
            if let i = e.blocks.indices.last, e.blocks[i].kind == .text {
                let existing = e.blocks[i].text.trimmingCharacters(in: .whitespacesAndNewlines)
                if existing.isEmpty { e.blocks[i].time = Date() }
                e.blocks[i].text = existing.isEmpty ? line : existing + "\n" + line
            } else {
                e.blocks.append(Block(kind: .text, text: line))
            }
        }
    }

    /// Makes sure a day ends with a writing block to type into (not saved unless written in).
    func ensureTrailingText(_ key: String) {
        var e = entries[key] ?? Entry(id: key)
        if let last = e.blocks.last, last.kind == .text { if entries[key] == nil { entries[key] = e }; return }
        e.blocks.append(Block(kind: .text))
        entries[key] = e
    }

    func removeBlock(_ key: String, _ id: UUID) {
        guard let block = entries[key]?.blocks.first(where: { $0.id == id }) else { return }
        if let file = block.file { try? FileManager.default.removeItem(at: mediaURL(file, in: key)) }
        update(key) { e in
            e.blocks.removeAll { $0.id == id }
            // Merge neighbouring writing blocks that are now adjacent.
            var merged: [Block] = []
            for b in e.blocks {
                if b.kind == .text, let last = merged.last, last.kind == .text {
                    if last.isEmpty { merged[merged.count - 1] = b; continue }
                    if b.isEmpty { continue }
                    merged[merged.count - 1].text = last.text.trimmingCharacters(in: .newlines) + "\n\n" + b.text
                    continue
                }
                merged.append(b)
            }
            e.blocks = merged
        }
    }

    func deleteDay(_ key: String) {
        pendingSaves[key]?.cancel()
        pendingSaves[key] = nil
        let url = folder(for: key)
        try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
        entries[key] = nil
        onChange?(key)
    }

    /// Copies a file into the day's folder and returns its new name.
    func importFile(from source: URL, prefix: String, ext: String, into key: String) throws -> String {
        let dir = folder(for: key)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "\(prefix)-\(UUID().uuidString.prefix(8).lowercased()).\(ext)"
        try FileManager.default.copyItem(at: source, to: dir.appendingPathComponent(name))
        return name
    }

    func writeData(_ data: Data, prefix: String, ext: String, into key: String) throws -> String {
        let dir = folder(for: key)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "\(prefix)-\(UUID().uuidString.prefix(8).lowercased()).\(ext)"
        try data.write(to: dir.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// Saves a photo as JPEG, scaled down to at most 2400 px on the long side.
    func importPhoto(_ image: NSImage, into key: String) -> String? {
        guard let data = Self.jpegData(image, maxSide: 2400) else { return nil }
        return try? writeData(data, prefix: "photo", ext: "jpg", into: key)
    }

    static func jpegData(_ image: NSImage, maxSide: CGFloat) -> Data? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let scale = min(1, maxSide / max(w, h))
        let size = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(origin: .zero, size: size))
        guard let scaled = ctx.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: scaled)
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86])
    }

    // MARK: Saving

    private func scheduleSave(_ key: String) {
        pendingSaves[key]?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.saveNow(key) }
        }
        pendingSaves[key] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func flush() {
        for (key, work) in pendingSaves {
            work.cancel()
            saveNow(key)
        }
        pendingSaves.removeAll()
    }

    private func saveNow(_ key: String) {
        pendingSaves[key] = nil
        guard let entry = entries[key] else { return }
        defer { onChange?(key) }
        let dir = folder(for: key)
        let file = dir.appendingPathComponent("entry.json")
        if !entry.hasContent {
            // Nothing worth keeping: remove the empty page (but never media files).
            try? FileManager.default.removeItem(at: file)
            if let items = try? FileManager.default.contentsOfDirectory(atPath: dir.path), items.isEmpty {
                try? FileManager.default.removeItem(at: dir)
            }
            return
        }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try encoder.encode(entry).write(to: file, options: .atomic)
            lastSaved = Date()
        } catch {
            NSLog("Hibi: could not save \(key): \(error)")
        }
    }
}
