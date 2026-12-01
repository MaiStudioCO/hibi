import Foundation

enum BlockKind: String, Codable {
    case text, photo, voice, sketch, note
}

/// One piece of a day's page: a run of writing, a photo, a voice note, a sketch or a quick note.
struct Block: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var kind: BlockKind
    var time: Date = Date()
    /// Writing (text) or note body (note).
    var text: String = ""
    /// Media file name inside the day's folder (photo, voice, sketch).
    var file: String?
    /// Photo caption.
    var caption: String = ""
    /// Voice-note title.
    var title: String = ""
    /// Voice-note length in seconds.
    var duration: Double = 0
    /// Voice-note loudness samples (0…1) for the waveform.
    var levels: [Float] = []
    /// Sketch strokes, kept so a sketch can be reopened and edited.
    var strokes: [SketchStroke]?
    /// Voice-note transcript, made on this Mac by Whisper (nil = not transcribed yet).
    var transcript: String?
    /// Language Whisper detected, e.g. "tr" or "en".
    var transcriptLanguage: String?

    var isEmpty: Bool {
        switch kind {
        case .text, .note: return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .photo, .voice, .sketch: return file == nil
        }
    }
}

struct SketchStroke: Codable, Equatable {
    var points: [CGPoint]
    var color: UInt32
    var width: CGFloat
}

/// One day's page. The id is the day key, e.g. "2026-11-30".
struct Entry: Codable, Identifiable, Equatable {
    var id: String
    var title: String = ""
    var blocks: [Block] = []
    var favorite: Bool = false
    var created: Date = Date()
    var modified: Date = Date()

    var hasContent: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || blocks.contains { !$0.isEmpty }
    }

    var photos: [Block] { blocks.filter { $0.kind == .photo && $0.file != nil } }
    var voices: [Block] { blocks.filter { $0.kind == .voice && $0.file != nil } }
    var hasSketch: Bool { blocks.contains { $0.kind == .sketch && $0.file != nil } }
    var hasNote: Bool { blocks.contains { $0.kind == .note && !$0.isEmpty } }
    var hasWriting: Bool { blocks.contains { $0.kind == .text && !$0.isEmpty } || !title.isEmpty }

    /// All writing on the page, joined, for excerpts.
    var plainText: String {
        blocks.filter { $0.kind == .text && !$0.isEmpty }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: " ")
    }

    var excerpt: String {
        if !plainText.isEmpty { return plainText }
        if let note = blocks.first(where: { $0.kind == .note && !$0.isEmpty }) { return note.text }
        if let t = voices.first(where: { !($0.transcript ?? "").isEmpty })?.transcript { return t }
        if let v = voices.first { return "Voice note, \(v.title.isEmpty ? "untitled" : v.title)." }
        if let p = photos.first, !p.caption.isEmpty { return p.caption }
        if hasSketch { return "A sketch." }
        if !photos.isEmpty { return photos.count == 1 ? "A photo." : "\(photos.count) photos." }
        return ""
    }

    var date: Date { DayKey.date(from: id) ?? created }
}

extension TimeInterval {
    /// 3:42
    var clock: String {
        let s = Int(self.rounded())
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
}
