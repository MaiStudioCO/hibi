// Draws Hibi's app icon and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift
import AppKit
import CoreText

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let fontURL = root.appendingPathComponent("Resources/Fonts/ShipporiMincho-Hibi.ttf")
CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func draw(size: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024
    // macOS icon grid: 824×824 tile centred on a 1024 canvas.
    let tile = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let path = NSBezierPath(roundedRect: tile, xRadius: 185 * s, yRadius: 185 * s)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
    shadow.shadowBlurRadius = 18 * s
    shadow.shadowOffset = NSSize(width: 0, height: -8 * s)
    shadow.set()
    color(0xF6F1E7).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()

    // A faint washi band, like the sidebar.
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    color(0xEFE8DA).setFill()
    NSRect(x: tile.minX, y: tile.minY, width: tile.width, height: 210 * s).fill()
    color(0xE2D9C8).setFill()
    NSRect(x: tile.minX, y: tile.minY + 210 * s, width: tile.width, height: 3 * s).fill()
    NSGraphicsContext.restoreGraphicsState()

    // Persimmon sun.
    color(0xB84A33).setFill()
    NSBezierPath(ovalIn: NSRect(x: 676 * s, y: 600 * s, width: 140 * s, height: 140 * s)).fill()

    // 日 in Shippori Mincho.
    let font = NSFont(name: "ShipporiMincho-Regular", size: 520 * s) ?? NSFont(name: "Hiragino Mincho ProN", size: 520 * s)!
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(0x1C1A17)]
    let str = NSAttributedString(string: "日", attributes: attrs)
    let b = str.size()
    str.draw(at: NSPoint(x: 512 * s - b.width / 2 - 40 * s, y: 330 * s - b.height * 0.18))

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Hibi.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! draw(size: CGFloat(base)).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! draw(size: CGFloat(base * 2)).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let out = root.appendingPathComponent("Resources/AppIcon.icns")
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try! p.run()
p.waitUntilExit()

print("Wrote \(out.path)")
