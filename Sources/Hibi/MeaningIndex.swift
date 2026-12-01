import Foundation
import CryptoKit

/// A piece of a day that gets its own vector: a run of writing, a voice transcript,
/// a note or a photo caption (long writing is split into several).
struct MeaningChunk: Equatable {
    let key: String
    let blockID: UUID?
    let kind: BlockKind?
    let text: String
}

/// The pure part of search by meaning: chunking, fingerprints, storage format and ranking.
enum MeaningIndex {
    static let maxChunk = 1000
    /// Bumped when chunking or the model changes, so old indexes are rebuilt.
    static let modelID = "embeddinggemma-2-q8/256/v1"

    static func chunks(for e: Entry) -> [MeaningChunk] {
        var out: [MeaningChunk] = []
        func add(_ text: String, _ b: Block) {
            for piece in split(text) { out.append(MeaningChunk(key: e.id, blockID: b.id, kind: b.kind, text: piece)) }
        }
        for b in e.blocks {
            switch b.kind {
            case .text, .note: add(b.text, b)
            case .voice:
                let parts = [b.title, b.transcript ?? ""].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                add(parts.joined(separator: ". "), b)
            case .photo: add(b.caption, b)
            case .sketch: break
            }
        }
        let title = e.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.isEmpty && !title.isEmpty {
            out.append(MeaningChunk(key: e.id, blockID: nil, kind: nil, text: title))
        }
        return out
    }

    /// Paragraphs packed into pieces of at most `limit` characters; a paragraph that is
    /// longer is cut at sentence ends (or spaces, failing that).
    static func split(_ text: String, limit: Int = maxChunk) -> [String] {
        let paragraphs = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var pieces: [String] = []
        var current = ""
        func flush() { if !current.isEmpty { pieces.append(current); current = "" } }
        for p in paragraphs.flatMap({ cut($0, limit) }) {
            if current.isEmpty { current = p }
            else if current.count + 1 + p.count <= limit { current += "\n" + p }
            else { flush(); current = p }
        }
        flush()
        return pieces
    }

    private static func cut(_ p: String, _ limit: Int) -> [String] {
        guard p.count > limit else { return [p] }
        var out: [String] = []
        var rest = Substring(p)
        while rest.count > limit {
            let window = rest.prefix(limit)
            let end = window.lastIndex(where: { ".!?…".contains($0) }).map { rest.index(after: $0) }
                ?? window.lastIndex(of: " ")
                ?? window.endIndex
            let piece = rest[..<end].trimmingCharacters(in: .whitespaces)
            if !piece.isEmpty { out.append(piece) }
            rest = rest[end...].drop(while: { $0 == " " })
        }
        if !rest.isEmpty { out.append(String(rest)) }
        return out
    }

    /// Changes whenever anything that is embedded changes.
    static func fingerprint(_ e: Entry, _ chunks: [MeaningChunk]) -> String {
        var h = SHA256()
        h.update(data: Data(modelID.utf8))
        h.update(data: Data([0x1f]))
        h.update(data: Data(e.title.utf8))
        for c in chunks {
            h.update(data: Data([0x1e]))
            h.update(data: Data(c.text.utf8))
        }
        return h.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: Storage

    struct Item: Codable {
        var hash: String
        var vectors: Data   // Float32, chunk after chunk
    }

    struct File: Codable {
        var model: String
        var dims: Int
        var items: [String: Item]
    }

    static func pack(_ vs: [[Float]]) -> Data {
        var d = Data(capacity: vs.count * Embedder.dimensions * 4)
        for v in vs { v.withUnsafeBufferPointer { d.append(Data(buffer: $0)) } }
        return d
    }

    static func unpack(_ d: Data, dims: Int) -> [[Float]] {
        let floats: [Float] = d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        guard dims > 0 else { return [] }
        return stride(from: 0, to: floats.count - dims + 1, by: dims).map { Array(floats[$0..<$0 + dims]) }
    }

    // MARK: Ranking

    struct Hit: Equatable {
        let key: String
        let chunk: Int
        let score: Float
    }

    /// Below this nothing is shown, however few results there are.
    /// (Calibrated on a mixed Turkish/English journal: related days score ~0.72–0.85.)
    static let floor: Float = 0.70
    /// Results must be within this of the best match; EmbeddingGemma's scores sit close together.
    static let margin: Float = 0.04

    /// Best chunk per day, strongest first.
    static func rank(_ query: [Float], _ items: [String: [[Float]]], limit: Int = 20) -> [Hit] {
        var best: [Hit] = []
        for (key, vs) in items {
            var top: Hit?
            for (i, v) in vs.enumerated() {
                let s = Vectors.dot(query, v)
                if s > (top?.score ?? -1) { top = Hit(key: key, chunk: i, score: s) }
            }
            if let top { best.append(top) }
        }
        best.sort { $0.score != $1.score ? $0.score > $1.score : $0.key > $1.key }
        guard let first = best.first else { return [] }
        let cutoff = max(floor, first.score - margin)
        return Array(best.prefix { $0.score >= cutoff }.prefix(limit))
    }
}
