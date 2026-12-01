import XCTest
import AppKit
@testable import Hibi

final class SlashCommandTests: XCTestCase {
    func testEmptyQueryListsEverything() {
        XCTAssertEqual(SlashCommand.matching(""), [.title, .photo, .voice, .sketch, .note])
    }

    func testPrefixFilters() {
        XCTAssertEqual(SlashCommand.matching("ph").first, .photo)
        XCTAssertEqual(SlashCommand.matching("PH").first, .photo)
        XCTAssertEqual(SlashCommand.matching("v"), [.voice])
        XCTAssertEqual(SlashCommand.matching("sk"), [.sketch])
        XCTAssertEqual(SlashCommand.matching("ti"), [.title])
        // "note" is the quick note first, then the voice note.
        XCTAssertEqual(SlashCommand.matching("note"), [.note, .voice])
        XCTAssertEqual(SlashCommand.matching("zzz"), [])
    }

    func testTurkish() {
        XCTAssertEqual(SlashCommand.matching("fotoğ"), [.photo])
        XCTAssertEqual(SlashCommand.matching("FOTOĞ"), [.photo])
        XCTAssertEqual(SlashCommand.matching("fotog"), [.photo])
        XCTAssertEqual(SlashCommand.matching("başlık"), [.title])
        XCTAssertEqual(SlashCommand.matching("BAŞLIK"), [.title])
        XCTAssertEqual(SlashCommand.matching("baslik"), [.title])
        XCTAssertEqual(SlashCommand.matching("çiz"), [.sketch])
        XCTAssertEqual(SlashCommand.matching("kayıt"), [.voice])
        XCTAssertEqual(SlashCommand.matching("KAYIT"), [.voice])
        XCTAssertEqual(SlashCommand.matching("not").first, .note)
        XCTAssertEqual(SlashCommand.fold("İıIi"), "iiii")
    }
}

@MainActor
final class SlashMenuTests: XCTestCase {
    private func makeTextView(_ text: String = "") -> NSTextView {
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        tv.string = text
        tv.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        return tv
    }

    /// Types like the keyboard does: ask, replace, then report the change.
    private func type(_ s: String, into tv: NSTextView, menu: SlashMenu) {
        for ch in s {
            let str = String(ch)
            let range = tv.selectedRange()
            menu.textView(tv, willReplace: range, with: str)
            tv.textStorage?.replaceCharacters(in: range, with: str)
            tv.setSelectedRange(NSRange(location: range.location + (str as NSString).length, length: 0))
            menu.refresh(tv)
        }
    }

    func testOpensAtLineStartAndAfterSpace() {
        let menu = SlashMenu()
        let tv = makeTextView()
        type("/", into: tv, menu: menu)
        XCTAssertTrue(menu.isOpen)
        menu.close()

        let tv2 = makeTextView("Bugün güzeldi ")
        type("/", into: tv2, menu: menu)
        XCTAssertTrue(menu.isOpen)
        menu.close()

        let tv3 = makeTextView("ılık şehir\n")
        type("/", into: tv3, menu: menu)
        XCTAssertTrue(menu.isOpen)
    }

    func testDoesNotOpenMidWord() {
        let menu = SlashMenu()
        let tv = makeTextView("ve/veya")
        tv.setSelectedRange(NSRange(location: 2, length: 0))
        type("/", into: tv, menu: menu)
        XCTAssertFalse(menu.isOpen)
        let tv2 = makeTextView("1")
        type("/2", into: tv2, menu: menu)
        XCTAssertFalse(menu.isOpen)
    }

    func testFiltersAndSpaceCloses() {
        let menu = SlashMenu()
        let tv = makeTextView("Çay içtik\n")
        type("/fotoğ", into: tv, menu: menu)
        XCTAssertTrue(menu.isOpen)
        XCTAssertEqual(menu.query, "fotoğ")
        XCTAssertEqual(menu.items, [.photo])
        type(" ", into: tv, menu: menu)
        XCTAssertFalse(menu.isOpen)
        XCTAssertEqual(tv.string, "Çay içtik\n/fotoğ ")
    }

    func testNoMatchCloses() {
        let menu = SlashMenu()
        let tv = makeTextView()
        type("/xq", into: tv, menu: menu)
        XCTAssertFalse(menu.isOpen)
        XCTAssertEqual(tv.string, "/xq")
    }

    func testBackspacingTheSlashCloses() {
        let menu = SlashMenu()
        let tv = makeTextView("a ")
        type("/", into: tv, menu: menu)
        XCTAssertTrue(menu.isOpen)
        tv.textStorage?.replaceCharacters(in: NSRange(location: 2, length: 1), with: "")
        tv.setSelectedRange(NSRange(location: 2, length: 0))
        menu.refresh(tv)
        XCTAssertFalse(menu.isOpen)
    }

    func testPickRemovesQueryAndRuns() {
        let menu = SlashMenu()
        var picked: SlashCommand?
        menu.onPick = { picked = $0 }
        let tv = makeTextView("Şiir okudum\n")
        type("/ske", into: tv, menu: menu)
        menu.pick()
        XCTAssertEqual(picked, .sketch)
        XCTAssertEqual(tv.string, "Şiir okudum")
        XCTAssertFalse(menu.isOpen)
    }

    func testPickMidLineKeepsTheRest() {
        let menu = SlashMenu()
        var picked: SlashCommand?
        menu.onPick = { picked = $0 }
        let tv = makeTextView("ağaç  dalı")
        tv.setSelectedRange(NSRange(location: 5, length: 0))
        type("/v", into: tv, menu: menu)
        XCTAssertTrue(menu.isOpen)
        menu.move(1) // only one item, wraps around
        menu.pick()
        XCTAssertEqual(picked, .voice)
        XCTAssertEqual(tv.string, "ağaç  dalı")
    }

    func testArrowsWrap() {
        let menu = SlashMenu()
        let tv = makeTextView()
        type("/", into: tv, menu: menu)
        menu.move(-1)
        XCTAssertEqual(menu.highlighted, 4)
        menu.move(1)
        XCTAssertEqual(menu.highlighted, 0)
    }
}
