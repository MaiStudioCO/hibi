import SwiftUI
import AppKit

// MARK: - Colour
// "Photos and handwriting bring the colour. The interface stays ivory and ink,
//  with persimmon kept for the date, recording and the caret."

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    static let ivory = Color(hex: 0xF6F1E7)        // window
    static let paper = Color(hex: 0xFBF8F2)        // cards, inputs
    static let washi = Color(hex: 0xEFE8DA)        // sidebar
    static let hairline = Color(hex: 0xE2D9C8)     // rules
    static let ink = Color(hex: 0x1C1A17)          // type
    static let ink2 = Color(hex: 0x3D3832)         // secondary type
    static let inkSoft = Color(hex: 0x5E574D)      // meta
    static let meta = Color(hex: 0x6E665A)         // faint meta
    static let dim = Color(hex: 0x8A8173)          // future / quiet
    static let persimmon = Color(hex: 0xB84A33)    // accent
    static let persimmonDeep = Color(hex: 0x8F3624)
    static let persimmonWash = Color(hex: 0xF3DDD3) // notes, marks
    static let border = Color(hex: 0xD9CFBC)
    static let segment = Color(hex: 0xEBE3D4)
    static let rowRule = Color(hex: 0xECE4D6)
    static let menuHover = Color(hex: 0xF0EADF)
    static let barIdle = Color(hex: 0xC2B6A2)
    static let toggleOff = Color(hex: 0xC9BEAB)
    static let recordBorder = Color(hex: 0xE3B3A5)
    static let keycap = Color(hex: 0xE8B8AA)
    static let recordDot = Color(hex: 0xE0704F)
}

extension NSColor {
    static let hibiInk = NSColor(srgbRed: 0x1C / 255, green: 0x1A / 255, blue: 0x17 / 255, alpha: 1)
    static let hibiPersimmon = NSColor(srgbRed: 0xB8 / 255, green: 0x4A / 255, blue: 0x33 / 255, alpha: 1)
    static let hibiWash = NSColor(srgbRed: 0xF3 / 255, green: 0xDD / 255, blue: 0xD3 / 255, alpha: 1)
}

// MARK: - Type
// Shippori Mincho for the day numeral and Japanese lines, Newsreader for the page,
// Inter for controls.

enum Typeface {
    static let serifFamily = "Newsreader"
    static let sansFamily = "Inter"
    static let minchoFamily = "Shippori Mincho"

    static var hasSerif = NSFont(name: "Newsreader", size: 12) != nil || familyExists("Newsreader")
    static var hasSans = familyExists("Inter")
    static var hasMincho = familyExists("Shippori Mincho")

    private static func familyExists(_ family: String) -> Bool {
        NSFontManager.shared.availableMembers(ofFontFamily: family) != nil
    }

    static func refresh() {
        hasSerif = familyExists(serifFamily)
        hasSans = familyExists(sansFamily)
        hasMincho = familyExists(minchoFamily)
    }

    static func serif(_ size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        var f: Font = hasSerif ? .custom(serifFamily, size: size) : .system(size: size, design: .serif)
        f = f.weight(weight)
        return italic ? f.italic() : f
    }

    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let f: Font = hasSans ? .custom(sansFamily, size: size) : .system(size: size)
        return f.weight(weight)
    }

    static func mincho(_ size: CGFloat) -> Font {
        hasMincho ? .custom(minchoFamily, size: size) : .custom("Hiragino Mincho ProN", size: size)
    }

    // AppKit fonts for the text views.
    static func nsSerif(_ size: CGFloat, italic: Bool = false) -> NSFont {
        let base = NSFont(name: italic ? "Newsreader-Italic" : "Newsreader-Regular", size: size)
            ?? NSFontManager.shared.font(withFamily: serifFamily, traits: italic ? .italicFontMask : [], weight: 5, size: size)
            ?? NSFont(descriptor: NSFont.systemFont(ofSize: size).fontDescriptor.withDesign(.serif) ?? NSFont.systemFont(ofSize: size).fontDescriptor, size: size)
            ?? NSFont.systemFont(ofSize: size)
        return base
    }

    static func nsSans(_ size: CGFloat) -> NSFont {
        NSFont(name: "Inter-Regular", size: size)
            ?? NSFontManager.shared.font(withFamily: sansFamily, traits: [], weight: 5, size: size)
            ?? NSFont.systemFont(ofSize: size)
    }
}

// MARK: - Small shared styles

struct TrackedCaps: ViewModifier {
    var size: CGFloat = 12
    var color: Color = .persimmon
    var tracking: CGFloat = 0.18
    func body(content: Content) -> some View {
        content
            .font(Typeface.sans(size, weight: .semibold))
            .tracking(size * tracking)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

extension View {
    func trackedCaps(_ size: CGFloat = 12, color: Color = .persimmon, tracking: CGFloat = 0.18) -> some View {
        modifier(TrackedCaps(size: size, color: color, tracking: tracking))
    }
}

/// "BACKUP ———————" style section header.
struct SectionRule: View {
    let title: String
    var body: some View {
        HStack(spacing: 14) {
            Text(title).trackedCaps()
            Rectangle().fill(Color.hairline).frame(height: 1)
        }
    }
}

/// Vertical Japanese text (writing-mode: vertical-rl), one glyph per line.
struct VerticalText: View {
    let text: String
    var size: CGFloat = 14
    var spacing: CGFloat = 0.35
    var color: Color = .meta
    var body: some View {
        VStack(spacing: size * spacing * 0.6) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, ch in
                Text(String(ch))
                    .font(Typeface.mincho(size))
                    .foregroundStyle(color)
                    .frame(height: ch == "　" ? size * 0.6 : size)
            }
        }
        .contentShape(Rectangle())
        .help(Gloss.text(for: text) ?? "")
        .accessibilityHidden(true)
    }
}

/// The iOS-like toggle from the settings design.
struct HibiToggle: View {
    @Binding var isOn: Bool
    var label: String
    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? Color.persimmon : Color.toggleOff)
                Circle().fill(.white)
                    .frame(width: 20, height: 20)
                    .shadow(color: Color.ink.opacity(0.25), radius: 1, y: 1)
                    .padding(3)
            }
            .frame(width: 44, height: 26)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

struct OutlineButtonStyle: ButtonStyle {
    var height: CGFloat = 36
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.sans(13, weight: .medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: height)
            .background(RoundedRectangle(cornerRadius: 8).fill(configuration.isPressed ? Color.menuHover : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.border))
            .contentShape(Rectangle())
    }
}

struct InkButtonStyle: ButtonStyle {
    var height: CGFloat = 36
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.sans(13, weight: .medium))
            .foregroundStyle(Color.paper)
            .padding(.horizontal, 14)
            .frame(minHeight: height)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.ink.opacity(configuration.isPressed ? 0.85 : 1)))
            .contentShape(Rectangle())
    }
}

struct PersimmonPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.sans(13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .background(Capsule().fill(Color.persimmon.opacity(configuration.isPressed ? 0.85 : 1)))
            .contentShape(Capsule())
    }
}

/// Round 44pt icon button with a hairline border.
struct CircleIconButtonStyle: ButtonStyle {
    var filled = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(filled ? Color.paper : Color.ink)
            .frame(width: 44, height: 44)
            .background(Circle().fill(filled ? Color.ink : (configuration.isPressed ? Color.menuHover : Color.paper)))
            .overlay(Circle().strokeBorder(filled ? Color.ink : Color.border))
            .contentShape(Circle())
    }
}

struct GhostIconButtonStyle: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.ink2)
            .frame(width: 44, height: 44)
            .background(RoundedRectangle(cornerRadius: 8).fill(active || configuration.isPressed ? Color.paper : Color.clear))
            .contentShape(Rectangle())
    }
}

struct ChipStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.sans(13, weight: .medium))
            .foregroundStyle(selected ? Color.paper : Color.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(Capsule().fill(selected ? Color.ink : Color.clear))
            .overlay(Capsule().inset(by: 0.5).stroke(selected ? Color.ink : Color.border, lineWidth: 1))
            .contentShape(Capsule())
    }
}

/// Segmented control: List · Calendar · Seasons · Photos
struct Segmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, label in
                Button {
                    selection = value
                } label: {
                    Text(label)
                        .font(Typeface.sans(13, weight: .medium))
                        .foregroundStyle(selection == value ? Color.ink : Color.ink2)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selection == value ? Color.paper : Color.clear)
                                .shadow(color: selection == value ? Color.ink.opacity(0.08) : .clear, radius: 1, y: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.segment))
    }
}

/// Keyboard-shortcut hint chip, e.g. ⌘R on the Record button.
struct KeyHint: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Typeface.sans(11))
            .tracking(0.4)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.keycap))
    }
}
