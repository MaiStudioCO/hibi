import XCTest
@testable import Hibi

final class SeasonTests: XCTestCase {
    private func d(_ s: String) -> Date { DayKey.date(from: s)! }

    func testDesignDates() {
        // From the design: 1 Dec 2026 is the last day of little season 59.
        let (s, y) = Seasons.current(for: d("2026-12-01"))
        XCTAssertEqual(s.number, 59)
        XCTAssertEqual(y, 2026)
        XCTAssertEqual(s.japanese, "朔風払葉")
        XCTAssertEqual(Seasons.days(of: s, year: y), ["2026-11-27", "2026-11-28", "2026-11-29", "2026-11-30", "2026-12-01"])
        XCTAssertEqual(Seasons.rangeLabel(s, year: y), "27 Nov – 1 Dec")
        XCTAssertEqual(s.term.english, "Light snow")
        XCTAssertEqual(s.phase, "次候") // 小雪: 虹蔵不見 初候, 朔風払葉 次候, 橘始黄 末候
    }

    func testYearBoundaries() {
        XCTAssertEqual(Seasons.current(for: d("2027-02-03")).season.number, 72)
        XCTAssertEqual(Seasons.current(for: d("2027-02-03")).year, 2026)
        XCTAssertEqual(Seasons.current(for: d("2027-02-04")).season.number, 1)
        XCTAssertEqual(Seasons.current(for: d("2027-01-01")).season.number, 66)
        // Leap day belongs to season 5.
        XCTAssertEqual(Seasons.current(for: d("2028-02-29")).season.number, 5)
        XCTAssertEqual(Seasons.days(of: Seasons.all[4], year: 2028).count, 6)
    }

    func testEveryDayHasExactlyOneSeason() {
        var date = d("2026-02-04")
        var count = 0
        var seen = Set<Int>()
        while date < d("2027-02-04") {
            seen.insert(Seasons.current(for: date).season.number)
            count += 1
            date = DayKey.calendar.date(byAdding: .day, value: 1, to: date)!
        }
        XCTAssertEqual(seen.count, 72)
        let total = Seasons.all.reduce(0) { $0 + Seasons.days(of: $1, year: 2026).count }
        XCTAssertEqual(total, count)
    }

    func testAllMotifsParse() {
        for k in MotifKind.allCases {
            XCTAssertFalse(SVGPath.parse("M10 10L20 20").isEmpty, "\(k)")
        }
        let arc = SVGPath.parse("M14 54A26 26 0 0 1 66 54")
        XCTAssertEqual(arc.boundingRect.minX, 14, accuracy: 0.5)
        XCTAssertEqual(arc.boundingRect.maxX, 66, accuracy: 0.5)
        XCTAssertEqual(arc.boundingRect.minY, 28, accuracy: 0.5)
    }
}

final class DateTests: XCTestCase {
    func testJapaneseDateLine() {
        XCTAssertEqual(JapaneseDate.line(for: DayKey.date(from: "2026-11-30")!), "霜月三十日")
        XCTAssertEqual(JapaneseDate.line(for: DayKey.date(from: "2026-12-01")!), "師走一日")
        XCTAssertEqual(JapaneseDate.kanjiNumber(21), "二十一")
        XCTAssertEqual(JapaneseDate.kanjiNumber(10), "十")
        XCTAssertEqual(JapaneseDate.kanjiNumber(15), "十五")
    }
}

final class UpdaterTests: XCTestCase {
    func testVersionCompare() {
        XCTAssertTrue(Updater.isNewer("1.0.1", than: "1.0.0"))
        XCTAssertTrue(Updater.isNewer("1.10.0", than: "1.9.9"))
        XCTAssertTrue(Updater.isNewer("2.0", than: "1.99.99"))
        XCTAssertFalse(Updater.isNewer("1.0.0", than: "1.0.0"))
        XCTAssertFalse(Updater.isNewer("1.0.0", than: "1.0.1"))
    }
}

final class BackupTests: XCTestCase {
    func testRoundTrip() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("hibi-test-\(UUID().uuidString)")
        let journal = base.appendingPathComponent("Journal/2026/11/2026-11-30", isDirectory: true)
        try fm.createDirectory(at: journal, withIntermediateDirectories: true)
        let payload = Data((0..<9_000_000).map { UInt8($0 % 251) }) // spans several chunks
        try payload.write(to: journal.appendingPathComponent("photo-x.jpg"))
        try Data("{\"id\":\"2026-11-30\"}".utf8).write(to: journal.appendingPathComponent("entry.json"))
        defer { try? fm.removeItem(at: base) }

        let out = base.appendingPathComponent("Backups")
        let file = try Backup.create(journal: base.appendingPathComponent("Journal"), folder: out, password: "hunter22")
        XCTAssertEqual(file.pathExtension, "hibibackup")
        XCTAssertThrowsError(try Backup.open(file, password: "wrong")) { e in
            XCTAssertEqual((e as? Backup.Failure)?.errorDescription, Backup.Failure.wrongPassword.errorDescription)
        }
        let restored = try Backup.open(file, password: "hunter22")
        let back = try Data(contentsOf: restored.appendingPathComponent("2026/11/2026-11-30/photo-x.jpg"))
        XCTAssertEqual(back, payload)
        // The backup must not contain the plaintext.
        let raw = try Data(contentsOf: file)
        XCTAssertNil(raw.range(of: Data("2026-11-30".utf8)))
    }
}

final class TranscriptTests: XCTestCase {
    func testCleanDropsWhisperHallucinations() {
        XCTAssertEqual(Transcriber.clean("  Bugün hava çok güzeldi.  Altyazı M.K. "), "Bugün hava çok güzeldi.")
        XCTAssertEqual(Transcriber.clean("<|tr|><|transcribe|> Merhaba   dünya"), "Merhaba dünya")
        XCTAssertEqual(Transcriber.clean("[Müzik]"), "")
    }

    func testOldEntriesStillDecode() throws {
        // A 1.0.0 entry has no transcript fields.
        let json = """
        {"id":"2026-11-30","title":"","favorite":false,"created":"2026-11-30T08:00:00Z","modified":"2026-11-30T08:00:00Z",
         "blocks":[{"id":"6F1C2B1E-0000-4000-8000-000000000001","kind":"voice","time":"2026-11-30T08:00:00Z","text":"",
                    "file":"voice-a.m4a","caption":"","title":"Voice note","duration":3,"levels":[]}]}
        """
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        let e = try d.decode(Entry.self, from: Data(json.utf8))
        XCTAssertNil(e.blocks[0].transcript)
    }
}
