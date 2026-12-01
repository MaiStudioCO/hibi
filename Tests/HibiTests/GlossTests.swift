import XCTest
@testable import Hibi

final class GlossTests: XCTestCase {
    func testEveryJapaneseLabelHasAMeaning() {
        XCTAssertNotNil(Gloss.text(for: "日々"))
        for s in Seasons.all {
            XCTAssertNotNil(Gloss.text(for: s.japanese), s.japanese)
            XCTAssertNotNil(Gloss.text(for: "\(s.term.japanese)　\(s.phase)"), s.japanese)
        }
        for t in SolarTerm.all { XCTAssertNotNil(Gloss.text(for: t.japanese), t.japanese) }
        // Every day of a leap year.
        let cal = DayKey.calendar
        var d = cal.date(from: DateComponents(year: 2028, month: 1, day: 1))!
        for _ in 0..<366 {
            XCTAssertNotNil(Gloss.text(for: JapaneseDate.line(for: d)), JapaneseDate.line(for: d))
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
    }

    func testWording() {
        XCTAssertEqual(Gloss.text(for: "師走一日"),
                       "師走一日 · Shiwasu, the 1st\n師走 (Shiwasu) is the old name for December: when even teachers run, the year’s end is so busy.")
        XCTAssertTrue(Gloss.text(for: "朔風払葉")!.contains("Little season 59 of 72: the middle five days of 小雪"))
        XCTAssertTrue(Gloss.text(for: "霜月二十二日")!.contains("the 22nd"))
        XCTAssertNil(Gloss.text(for: "Canal day"))
    }
}
