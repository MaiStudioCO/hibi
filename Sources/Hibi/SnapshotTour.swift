import SwiftUI
import AppKit

/// Development aid: `HIBI_SNAPSHOT_DIR=/some/dir` makes Hibi walk through its screens,
/// save a PNG of each, and quit. Used to check the UI against the design without clicking around.
@MainActor
enum SnapshotTour {
    static func runIfRequested(_ app: AppModel) {
        guard let dir = ProcessInfo.processInfo.environment["HIBI_SNAPSHOT_DIR"], !dir.isEmpty else { return }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let only = ProcessInfo.processInfo.environment["HIBI_SNAPSHOT_ONLY"]?.split(separator: ",").map(String.init)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            let steps: [(String, () -> Void)] = [
                ("01-today", { app.openToday() }),
                ("02-today-addmenu", { app.addMenuOpen = true }),
                ("02b-today-slash", { app.addMenuOpen = false; typeInPage("/") }),
                ("02c-today-slash-filter", { typeInPage("fo") }),
                ("03-mixed-day", { undoTyping(); app.addMenuOpen = false; app.go(.day(DayKey.adding(days: -1, to: app.todayKey))) }),
                ("03b-past-slash-turkish", { typeInPage("\nŞöyle ılık bir gün /fotoğ") }),
                ("03c-past-slash-ime", { undoTyping(); typeInPage("\n/ç", marked: "i") }),
                ("04-journal-list", { undoTyping(); app.journalTab = .list; app.go(.journal) }),
                ("05-journal-calendar", { app.calendarMonth = DayKey.date(from: DayKey.adding(days: -1, to: app.todayKey)) ?? Date(); app.journalTab = .calendar }),
                ("06-journal-seasons", { app.journalTab = .seasons }),
                ("07-journal-photos", { app.journalTab = .photos }),
                ("08-season-spread", { let c = Seasons.current(); app.go(.season(number: c.season.number, year: c.year)) }),
                ("09-search", { app.searchQuery = "canal"; app.openSearch() }),
                ("09b-search-voice", { app.searchQuery = "tea"; app.openSearch() }),
                ("09c-voice-day", { app.go(.day(DayKey.adding(days: -5, to: app.todayKey))) }),
                ("10-settings", { app.go(.settings) }),
                ("11-lock", { app.lockEnabled = true; app.locked = true }),
            ]
            for (name, action) in steps where only == nil || only!.contains(name) {
                action()
                if let h = ProcessInfo.processInfo.environment["HIBI_SNAPSHOT_HEIGHT"].flatMap(Double.init),
                   let w = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 600 }) {
                    w.setFrame(NSRect(x: w.frame.minX, y: w.frame.minY, width: w.frame.width, height: h), display: true)
                }
                try? await Task.sleep(for: .seconds(0.9))
                capture(to: out.appendingPathComponent("\(name).png"))
            }
            app.locked = false
            app.lockEnabled = false
            NSApp.terminate(nil)
        }
    }

    // Typing into the page, for the "/" menu steps. What's typed is removed again afterwards.
    private static var typed: (view: PageTextView, from: Int)?

    private static func typeInPage(_ text: String, marked: String? = nil) {
        guard let root = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 600 })?.contentView else { return }
        var pages: [PageTextView] = []
        func walk(_ v: NSView) {
            if let tv = v as? PageTextView, (tv.delegate as? GrowingTextView.Coordinator)?.parent.slash != nil { pages.append(tv) }
            v.subviews.forEach(walk)
        }
        walk(root)
        guard let tv = pages.last else { return }
        if typed?.view !== tv {
            tv.focusAtEnd()
            typed = (tv, (tv.string as NSString).length)
        }
        for ch in text {
            tv.insertText(String(ch), replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        // Composing text, as an input method would leave it.
        if let marked {
            tv.setMarkedText(marked, selectedRange: NSRange(location: (marked as NSString).length, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
        }
    }

    private static func undoTyping() {
        guard let (tv, from) = typed else { return }
        typed = nil
        if tv.hasMarkedText() { tv.unmarkText() }
        tv.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        let range = NSRange(location: from, length: (tv.string as NSString).length - from)
        if range.length > 0, tv.shouldChangeText(in: range, replacementString: "") {
            tv.textStorage?.replaceCharacters(in: range, with: "")
            tv.didChangeText()
        }
    }

    static func capture(to url: URL) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil && $0.frame.width > 600 }),
              let view = window.contentView else { return }
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        view.cacheDisplay(in: bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
