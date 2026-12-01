import SwiftUI
import AppKit

/// A borderless, self-sizing text view for writing on the page.
/// Return makes a new line; the caret is persimmon.
struct GrowingTextView: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont
    var lineHeight: CGFloat
    var color: NSColor = .hibiInk
    var autofocus: Bool = false
    var focusToken: Int = 0
    var onFocusChange: ((Bool) -> Void)? = nil
    /// When set, typing "/" opens the page's add menu at the caret.
    var slash: SlashMenu? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> PageTextView {
        let tv = PageTextView(frame: .zero)
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.drawsBackground = false
        tv.isVerticallyResizable = false
        tv.isHorizontallyResizable = false
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = true
        tv.isAutomaticQuoteSubstitutionEnabled = true
        tv.isAutomaticDashSubstitutionEnabled = true
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = true
        tv.insertionPointColor = .hibiPersimmon
        tv.selectedTextAttributes = [.backgroundColor: NSColor.hibiWash]
        tv.focusRingType = .none
        tv.string = text
        apply(to: tv)
        context.coordinator.styleKey = "\(font.fontName)-\(font.pointSize)-\(lineHeight)"
        tv.onFocus = { focused in context.coordinator.parent.onFocusChange?(focused) }
        if autofocus {
            DispatchQueue.main.async { tv.focusAtEnd() }
        }
        context.coordinator.lastFocusToken = focusToken
        return tv
    }

    func updateNSView(_ tv: PageTextView, context: Context) {
        context.coordinator.parent = self
        let styleKey = "\(font.fontName)-\(font.pointSize)-\(lineHeight)"
        var restyle = styleKey != context.coordinator.styleKey
        if tv.string != text && !context.coordinator.isEditing && !tv.hasMarkedText() {
            tv.string = text
            restyle = true
        }
        if restyle {
            context.coordinator.styleKey = styleKey
            apply(to: tv)
        }
        if autofocus && focusToken != context.coordinator.lastFocusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async { tv.focusAtEnd() }
        }
        tv.invalidateIntrinsicContentSize()
    }

    private func apply(to tv: PageTextView) {
        let para = NSMutableParagraphStyle()
        para.minimumLineHeight = lineHeight
        para.maximumLineHeight = lineHeight
        let baseline = (lineHeight - (font.ascender - font.descender)) / 2
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: color, .paragraphStyle: para, .baselineOffset: max(0, baseline),
        ]
        tv.typingAttributes = attrs
        tv.defaultParagraphStyle = para
        if let storage = tv.textStorage, storage.length > 0 {
            storage.beginEditing()
            storage.setAttributes(attrs, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
        tv.lineHeight = lineHeight
    }

    @MainActor
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PageTextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 600
        return CGSize(width: width, height: nsView.height(forWidth: width))
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: GrowingTextView
        var isEditing = false
        var lastFocusToken = 0
        var styleKey = ""
        init(_ p: GrowingTextView) { parent = p }

        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? PageTextView else { return }
            isEditing = true
            parent.text = tv.string
            isEditing = false
            tv.invalidateIntrinsicContentSize()
            parent.slash?.refresh(tv)
        }

        // MARK: "/" menu

        func textView(_ tv: NSTextView, shouldChangeTextIn range: NSRange, replacementString string: String?) -> Bool {
            parent.slash?.textView(tv, willReplace: range, with: string)
            return true
        }

        func textViewDidChangeSelection(_ n: Notification) {
            guard let tv = n.object as? NSTextView, let slash = parent.slash, slash.isOwner(tv) else { return }
            slash.refresh(tv)
        }

        /// While the menu is open, arrows move the highlight, Return or Tab picks, Esc closes.
        /// These arrive after the input method, so composing (marked) text is never interrupted.
        func textView(_ tv: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard let slash = parent.slash, slash.isOwner(tv), !tv.hasMarkedText() else { return false }
            switch selector {
            case #selector(NSResponder.moveUp(_:)): slash.move(-1)
            case #selector(NSResponder.moveDown(_:)): slash.move(1)
            case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)): slash.pick()
            case #selector(NSResponder.cancelOperation(_:)): slash.close()
            default: return false
            }
            return true
        }
    }
}

final class PageTextView: NSTextView {
    var lineHeight: CGFloat = 30
    var onFocus: ((Bool) -> Void)?

    func height(forWidth width: CGFloat) -> CGFloat {
        guard let lm = layoutManager, let tc = textContainer else { return lineHeight }
        if abs(tc.size.width - width) > 0.5 {
            tc.size = NSSize(width: width, height: .greatestFiniteMagnitude)
        }
        lm.ensureLayout(for: tc)
        var h = lm.usedRect(for: tc).height
        if string.isEmpty || string.hasSuffix("\n") { h += string.isEmpty ? 0 : lineHeight }
        return max(lineHeight, ceil(h))
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: height(forWidth: bounds.width > 0 ? bounds.width : 600))
    }

    override func didChangeText() {
        super.didChangeText()
        invalidateIntrinsicContentSize()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        textContainer?.size = NSSize(width: newSize.width, height: .greatestFiniteMagnitude)
    }

    func focusAtEnd() {
        guard let w = window else { return }
        w.makeFirstResponder(self)
        setSelectedRange(NSRange(location: (string as NSString).length, length: 0))
        scrollRangeToVisible(selectedRange())
    }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { onFocus?(true) }
        return ok
    }

    override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        if ok { onFocus?(false) }
        return ok
    }

    // Paste images straight onto the page.
    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        if pb.string(forType: .string) == nil,
           let images = pb.readObjects(forClasses: [NSImage.self]) as? [NSImage], !images.isEmpty {
            NotificationCenter.default.post(name: .hibiPasteImages, object: images)
            return
        }
        pasteAsPlainText(sender)
    }
}

extension Notification.Name {
    static let hibiPasteImages = Notification.Name("hibiPasteImages")
}
