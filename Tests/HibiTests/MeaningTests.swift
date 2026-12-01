import XCTest
@testable import Hibi

final class MeaningTests: XCTestCase {
    func testChunksCoverWritingVoiceNotesAndCaptions() {
        var e = Entry(id: "2026-11-30", title: "Pazar")
        e.blocks = [
            Block(kind: .text, text: "Annemle sahilde yürüdük."),
            Block(kind: .voice, title: "Akşam", transcript: "Deniz çok sakindi."),
            Block(kind: .photo, file: "photo-1.jpg", caption: "Sahil"),
            Block(kind: .sketch, file: "sketch-1.png"),
            Block(kind: .note, text: "Ekmek al"),
            Block(kind: .text, text: "   "),
        ]
        let c = MeaningIndex.chunks(for: e)
        XCTAssertEqual(c.map(\.text), ["Annemle sahilde yürüdük.", "Akşam. Deniz çok sakindi.", "Sahil", "Ekmek al"])
        XCTAssertEqual(c.map(\.kind), [.text, .voice, .photo, .note])
    }

    func testTitleOnlyDayGetsOneChunk() {
        let e = Entry(id: "2026-11-30", title: "Quiet day")
        XCTAssertEqual(MeaningIndex.chunks(for: e).map(\.text), ["Quiet day"])
    }

    func testLongWritingIsSplitWithinLimit() {
        let sentence = "We walked by the sea and talked for a long time. "
        let text = String(repeating: sentence, count: 60) + "\n\nShort paragraph."
        let pieces = MeaningIndex.split(text, limit: 300)
        XCTAssertGreaterThan(pieces.count, 5)
        XCTAssertTrue(pieces.allSatisfy { $0.count <= 300 })
        XCTAssertTrue(pieces.dropLast().allSatisfy { $0.hasSuffix(".") })
        // Nothing is lost apart from whitespace.
        let squash = { (s: String) in s.filter { !$0.isWhitespace } }
        XCTAssertEqual(squash(pieces.joined()), squash(text))
    }

    func testFingerprintChangesOnlyWithEmbeddedText() {
        var e = Entry(id: "2026-11-30")
        e.blocks = [Block(kind: .text, text: "Tea on the balcony.")]
        let h1 = MeaningIndex.fingerprint(e, MeaningIndex.chunks(for: e))
        e.favorite = true
        e.modified = Date().addingTimeInterval(100)
        XCTAssertEqual(h1, MeaningIndex.fingerprint(e, MeaningIndex.chunks(for: e)))
        e.blocks[0].text = "Tea on the balcony, in the rain."
        XCTAssertNotEqual(h1, MeaningIndex.fingerprint(e, MeaningIndex.chunks(for: e)))
    }

    func testPackRoundTrip() {
        let vs: [[Float]] = [Array(repeating: 0.25, count: Embedder.dimensions), (0..<Embedder.dimensions).map { Float($0) }]
        XCTAssertEqual(MeaningIndex.unpack(MeaningIndex.pack(vs), dims: Embedder.dimensions), vs)
    }

    func testRankKeepsBestChunkPerDayAndCutsOffWeakOnes() {
        func v(_ a: Float, _ b: Float) -> [Float] { Vectors.normalized([a, b]) }
        let q = v(1, 0)
        let items: [String: [[Float]]] = [
            "2026-11-01": [v(0, 1), v(1, 0.1)],   // second chunk is a strong match
            "2026-11-02": [v(1, 0.3)],            // close
            "2026-11-03": [v(1, 1.2)],            // far below the best
            "2026-11-04": [v(0, 1)],              // unrelated
        ]
        let hits = MeaningIndex.rank(q, items)
        XCTAssertEqual(hits.map(\.key), ["2026-11-01", "2026-11-02"])
        XCTAssertEqual(hits.first?.chunk, 1)
    }

    func testPromptsFollowEmbeddingGemmaFormat() {
        XCTAssertEqual(Embedder.prompt("tired", as: .query), "task: search result | query: tired")
        XCTAssertEqual(Embedder.prompt("x", as: .document(title: nil)), "title: none | text: x")
        XCTAssertEqual(Embedder.prompt("x", as: .document(title: "Pazar")), "title: Pazar | text: x")
    }
}
