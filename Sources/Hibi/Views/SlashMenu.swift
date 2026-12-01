import SwiftUI
import AppKit

// MARK: - Commands

/// Things the "/" menu can add to a day page. They run the same actions as the + menu.
enum SlashCommand: String, CaseIterable, Identifiable {
    case title, photo, voice, sketch, note

    var id: String { rawValue }

    var title: String {
        switch self {
        case .title: return "Title"
        case .photo: return "Photo"
        case .voice: return "Voice note"
        case .sketch: return "Sketch"
        case .note: return "Quick note"
        }
    }

    var icon: String {
        switch self {
        case .title: return "textformat"
        case .photo: return "photo"
        case .voice: return "mic"
        case .sketch: return "scribble"
        case .note: return "note.text"
        }
    }

    var shortcut: String {
        switch self {
        case .title: return ""
        case .photo: return "⌘⇧P"
        case .voice: return "⌘R"
        case .sketch: return "⌘⇧K"
        case .note: return "⌘⇧N"
        }
    }

    /// Other words that find the item, in English and Turkish.
    var keywords: [String] {
        switch self {
        case .title: return ["heading", "başlık"]
        case .photo: return ["image", "picture", "foto", "fotoğraf", "resim", "görsel"]
        case .voice: return ["record", "recording", "audio", "ses", "sesli", "kayıt"]
        case .sketch: return ["draw", "drawing", "çizim", "çiz", "karalama"]
        case .note: return ["note", "not", "memo"]
        }
    }

    /// Commands matching what was typed after "/", best match first.
    /// Matching ignores case and accents, and treats Turkish ı/İ like i, so "/fotoğ", "/FOTOG" and "/başlık" all work.
    static func matching(_ query: String) -> [SlashCommand] {
        let q = fold(query)
        if q.isEmpty { return allCases }
        var scored: [(SlashCommand, Int)] = []
        for (i, c) in allCases.enumerated() {
            let title = fold(c.title)
            let words = title.split(separator: " ").map(String.init)
            let keys = c.keywords.map(fold)
            let score: Int?
            if title == q || keys.contains(q) { score = 0 }
            else if title.hasPrefix(q) { score = 1 }
            else if words.contains(where: { $0.hasPrefix(q) }) { score = 2 }
            else if keys.contains(where: { $0.hasPrefix(q) }) { score = 3 }
            else { score = nil }
            if let score { scored.append((c, score * 10 + i)) }
        }
        return scored.sorted { $0.1 < $1.1 }.map(\.0)
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ı", with: "i")
    }
}

// MARK: - Controller

/// Shared by the writing blocks on a day page: tracks the "/" the writer typed, what follows it,
/// and where the caret is, so the page can draw the menu there.
@MainActor
@Observable
final class SlashMenu {
    private(set) var isOpen = false
    private(set) var query = ""
    private(set) var items: [SlashCommand] = []
    var highlighted = 0
    /// The "/" character's rect, in window content coordinates (top-left origin), like SwiftUI's `.global`.
    private(set) var caret: CGRect = .zero

    @ObservationIgnored var onPick: ((SlashCommand) -> Void)?
    @ObservationIgnored private weak var textView: NSTextView?
    @ObservationIgnored private var anchor = 0
    /// Where the menu was last drawn (global coordinates), for closing on clicks elsewhere.
    @ObservationIgnored var menuFrame: CGRect = .zero
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var clickMonitor: Any?

    static let width: CGFloat = 248
    static let rowHeight: CGFloat = 32
    static let padding: CGFloat = 5
    var height: CGFloat { CGFloat(items.count) * Self.rowHeight + Self.padding * 2 }

    func isOwner(_ tv: NSTextView) -> Bool { isOpen && textView === tv }

    /// Called before a text view changes: opens the menu when "/" is typed at the start of a line or after a space.
    func textView(_ tv: NSTextView, willReplace range: NSRange, with string: String?) {
        guard string == "/", range.length == 0, !tv.hasMarkedText() else { return }
        let s = tv.string as NSString
        if range.location > 0 {
            let prev = s.character(at: range.location - 1)
            guard let scalar = Unicode.Scalar(prev), CharacterSet.whitespacesAndNewlines.contains(scalar) else { return }
        }
        pendingAnchor = (tv, range.location)
    }
    @ObservationIgnored private var pendingAnchor: (NSTextView, Int)?

    /// Called after the text or selection changes.
    func refresh(_ tv: NSTextView) {
        if let (pending, at) = pendingAnchor, pending === tv {
            pendingAnchor = nil
            open(tv, at: at)
        }
        guard isOpen, textView === tv else { return }
        // Leave the menu alone while an input method is composing (dead keys, Japanese).
        if tv.hasMarkedText() { return }
        let s = tv.string as NSString
        let sel = tv.selectedRange()
        guard anchor < s.length, s.character(at: anchor) == 0x2F /* "/" */,
              sel.length == 0, sel.location > anchor, sel.location <= s.length else { close(); return }
        let q = s.substring(with: NSRange(location: anchor + 1, length: sel.location - anchor - 1))
        guard q.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { close(); return }
        let matches = SlashCommand.matching(q)
        guard !matches.isEmpty else { close(); return }
        if q != query || matches != items { highlighted = 0 }
        query = q
        items = matches
        updateCaret()
    }

    private func open(_ tv: NSTextView, at location: Int) {
        if isOpen { close() }
        textView = tv
        anchor = location
        query = ""
        items = SlashCommand.allCases
        highlighted = 0
        isOpen = true
        updateCaret()
        // Follow the caret when the page scrolls, or when the page re-lays out around the text
        // (typing "/" on a blank page hides the title, which moves the writing up).
        let follow: (Notification) -> Void = { [weak self] _ in MainActor.assumeIsolated { self?.updateCaret() } }
        let clip = tv.enclosingScrollView?.contentView
        if let clip {
            observers.append(NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: clip, queue: .main, using: follow))
        }
        var v: NSView? = tv
        while let view = v, view !== clip {
            observers.append(NotificationCenter.default.addObserver(
                forName: NSView.frameDidChangeNotification, object: view, queue: .main, using: follow))
            v = view.superview
        }
        DispatchQueue.main.async { [weak self] in self?.updateCaret() }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.isOpen else { return }
                if let p = self.globalPoint(event), !self.menuFrame.insetBy(dx: -2, dy: -2).contains(p) { self.close() }
            }
            return event
        }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        query = ""
        items = []
        textView = nil
        menuFrame = .zero
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        if let m = clickMonitor { NSEvent.removeMonitor(m); clickMonitor = nil }
    }

    func move(_ delta: Int) {
        guard !items.isEmpty else { return }
        highlighted = (highlighted + delta + items.count) % items.count
    }

    /// Removes "/query" from the text and runs the command.
    func pick(_ command: SlashCommand? = nil) {
        guard isOpen, let tv = textView else { return }
        let chosen = command ?? (items.indices.contains(highlighted) ? items[highlighted] : nil)
        guard let chosen else { return }
        let s = tv.string as NSString
        var range = NSRange(location: anchor, length: min(1 + (query as NSString).length, s.length - anchor))
        // "/photo" alone on the last line: take the line break with it, so the page doesn't end in a blank line.
        if NSMaxRange(range) == s.length, anchor > 0, s.character(at: anchor - 1) == 0x0A {
            range = NSRange(location: anchor - 1, length: range.length + 1)
        }
        close()
        if tv.shouldChangeText(in: range, replacementString: "") {
            tv.textStorage?.replaceCharacters(in: range, with: "")
            tv.didChangeText()
            tv.setSelectedRange(NSRange(location: range.location, length: 0))
        }
        onPick?(chosen)
    }

    private func updateCaret() {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer,
              let content = tv.window?.contentView else { return }
        let length = (tv.string as NSString).length
        guard anchor < length else { return }
        let glyphs = lm.glyphRange(forCharacterRange: NSRange(location: anchor, length: 1), actualCharacterRange: nil)
        var rect = lm.boundingRect(forGlyphRange: glyphs, in: tc)
        let origin = tv.textContainerOrigin
        rect = rect.offsetBy(dx: origin.x, dy: origin.y)
        // Keep the "/" on screen: a new line at the foot of the page can land under the visible area
        // until the page grows. Scrolling moves the clip view, which calls back here.
        if tv.enclosingScrollView != nil, !tv.visibleRect.isEmpty, !tv.visibleRect.contains(rect) {
            tv.scrollToVisible(rect.insetBy(dx: 0, dy: -8))
        }
        var r = content.convert(rect, from: tv)
        if !content.isFlipped { r.origin.y = content.bounds.height - r.maxY }
        if r != caret { caret = r }
    }

    private func globalPoint(_ event: NSEvent) -> CGPoint? {
        guard let content = event.window?.contentView, event.window === textView?.window else { return nil }
        var p = content.convert(event.locationInWindow, from: nil)
        if !content.isFlipped { p.y = content.bounds.height - p.y }
        return p
    }

    /// Where to draw the menu inside a container (given in global coordinates):
    /// under the "/", or above it when there isn't room before the bottom bar.
    func menuOrigin(in container: CGRect, bottomInset: CGFloat) -> CGPoint {
        var x = caret.minX - 10
        x = min(max(x, container.minX + 12), container.maxX - Self.width - 12)
        var y = caret.maxY + 6
        if y + height > container.maxY - bottomInset, caret.minY - 6 - height > container.minY + 12 {
            y = caret.minY - 6 - height
        }
        menuFrame = CGRect(x: x, y: y, width: Self.width, height: height)
        return CGPoint(x: x - container.minX, y: y - container.minY)
    }
}

// MARK: - View

/// The inline "/" menu: paper card, hairline border, Inter rows, persimmon for the highlighted row.
struct SlashMenuView: View {
    let menu: SlashMenu

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(menu.items.enumerated()), id: \.element) { i, command in
                row(command, highlighted: i == menu.highlighted)
                    .onHover { if $0 { menu.highlighted = i } }
                    .onTapGesture { menu.pick(command) }
            }
        }
        .padding(SlashMenu.padding)
        .frame(width: SlashMenu.width)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.hairline))
        .shadow(color: Color.ink.opacity(0.14), radius: 16, y: 10)
        .shadow(color: Color.ink.opacity(0.06), radius: 1, y: 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Add to the page")
    }

    private func row(_ c: SlashCommand, highlighted: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: c.icon)
                .font(.system(size: 13))
                .frame(width: 18)
            Text(c.title).font(Typeface.sans(13, weight: .medium))
            Spacer(minLength: 8)
            if !c.shortcut.isEmpty {
                Text(c.shortcut)
                    .font(Typeface.sans(12))
                    .foregroundStyle(highlighted ? Color.white.opacity(0.8) : Color.inkSoft)
            }
        }
        .foregroundStyle(highlighted ? Color.white : Color.ink)
        .padding(.horizontal, 10)
        .frame(height: SlashMenu.rowHeight)
        .background(RoundedRectangle(cornerRadius: 6).fill(highlighted ? Color.persimmon : .clear))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(highlighted ? [.isButton, .isSelected] : .isButton)
    }
}
