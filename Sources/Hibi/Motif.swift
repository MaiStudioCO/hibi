import SwiftUI

/// The ink drawing for each little season. Every day written inks one of its five strokes;
/// write all five and it takes on its colour. Missed days simply stay pale.
enum MotifKind: String, CaseIterable {
    // From the design
    case frost, rain, maple, camellia, freeze, daffodil, rainbow, wind, citrus, closedsky
    // Drawn in the same hand for the rest of the year
    case thaw, bird, fish, sprout, mist, insect, blossom, thunder, pond, sun, grain, moon, dew
}

private struct MotifDef {
    var fill: String
    var strokes: [(String, CGFloat)]
    var color: UInt32
}

private func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> String {
    "M\(cx - r) \(cy)A\(r) \(r) 0 1 0 \(cx + r) \(cy)A\(r) \(r) 0 1 0 \(cx - r) \(cy)Z"
}

private func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> String {
    "M\(cx - rx) \(cy)A\(rx) \(ry) 0 1 0 \(cx + rx) \(cy)A\(rx) \(ry) 0 1 0 \(cx - rx) \(cy)Z"
}

/// A petal from the centre out to radius `r` at `angle` degrees.
private func petal(_ angle: CGFloat, r: CGFloat = 25, w: CGFloat = 11) -> String {
    let a = angle * .pi / 180
    let cx: CGFloat = 40, cy: CGFloat = 40
    let tip = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
    let mid = CGPoint(x: cx + cos(a) * r * 0.55, y: cy + sin(a) * r * 0.55)
    let n = CGPoint(x: -sin(a) * w, y: cos(a) * w)
    func f(_ p: CGPoint) -> String { String(format: "%.1f %.1f", p.x, p.y) }
    return "M40 40Q\(f(CGPoint(x: mid.x + n.x, y: mid.y + n.y))) \(f(tip))Q\(f(CGPoint(x: mid.x - n.x, y: mid.y - n.y))) 40 40Z"
}

private let defs: [MotifKind: MotifDef] = {
    let w: CGFloat = 2.2
    var d: [MotifKind: MotifDef] = [:]
    d[.frost] = MotifDef(fill: circle(40, 40, 9), strokes: [
        ("M40 12V68", w), ("M16 26L64 54", w), ("M16 54L64 26", w), ("M33 19L40 26L47 19", w), ("M33 61L40 54L47 61", w),
    ], color: 0xA9BCC9)
    d[.rain] = MotifDef(fill: ellipse(40, 68, 26, 5), strokes: [
        ("M22 14l-6 12", w), ("M42 10l-6 12", w), ("M62 16l-6 12", w), ("M32 38l-6 12", w), ("M54 42l-6 12", w),
    ], color: 0xB4C4CC)
    d[.maple] = MotifDef(fill: "M40 12L30 27L15 25L21 39L11 49L27 52L31 62L40 56L49 62L53 52L69 49L59 39L65 25L50 27Z", strokes: [
        ("M40 12L30 27L15 25L21 39L11 49L27 52L31 62L40 56", w), ("M40 12L50 27L65 25L59 39L69 49L53 52L49 62L40 56", w),
        ("M40 72V30", w), ("M40 46L24 34", w), ("M40 46L56 34", w),
    ], color: 0xE0AE48)
    d[.camellia] = MotifDef(fill: circle(40, 40, 24), strokes: [
        (circle(40, 25, 12), w), (circle(54.3, 35.4, 12), w), (circle(48.8, 52.1, 12), w), (circle(31.2, 52.1, 12), w), (circle(25.7, 35.4, 12), w),
    ], color: 0xC4473B)
    d[.freeze] = MotifDef(fill: "M12 30H68V58H12Z", strokes: [
        ("M12 30H68", w), ("M12 44H68", w), ("M12 58H68", w), ("M30 30L36 44L30 58", w), ("M52 30L48 44L54 58", w),
    ], color: 0xC9D3D8)
    d[.daffodil] = MotifDef(fill: circle(40, 30, 17), strokes: [
        ("M40 44V72", w), ("M40 66Q27 58 25 44", w),
        ("M22 30Q31 22 40 30Q31 38 22 30ZM58 30Q49 22 40 30Q49 38 58 30Z", w),
        ("M40 12Q48 21 40 30Q32 21 40 12ZM40 48Q48 39 40 30Q32 39 40 48Z", w), (circle(40, 30, 5), w),
    ], color: 0xF0D27A)
    d[.rainbow] = MotifDef(fill: "M14 54A26 26 0 0 1 66 54L54 54A14 14 0 0 0 26 54Z", strokes: [
        ("M14 54A26 26 0 0 1 66 54", w), ("M20 54A20 20 0 0 1 60 54", w), ("M26 54A14 14 0 0 1 54 54", w),
        ("M8 62Q17 52 28 58Q37 50 47 58Q57 51 68 60", w), ("M8 68H72", w),
    ], color: 0xE8BBA4)
    d[.wind] = MotifDef(fill: "M56 16Q68 10 73 20Q64 27 56 16ZM60 54Q71 48 74 60Q64 65 60 54Z", strokes: [
        ("M8 28Q32 18 50 26Q62 32 56 40Q50 44 46 38", w), ("M8 44Q28 38 44 46", w), ("M12 60Q34 54 52 60", w),
        ("M56 16Q68 10 73 20Q64 27 56 16Z", w), ("M60 54Q71 48 74 60Q64 65 60 54Z", w),
    ], color: 0xC1773A)
    d[.citrus] = MotifDef(fill: circle(40, 47, 21), strokes: [
        (circle(40, 47, 21), w), ("M40 26V18", w), ("M40 24Q50 11 63 15Q55 28 40 24Z", w), ("M29 41Q31 35 37 33", w), ("M33 59Q40 63 48 59", w),
    ], color: 0xE8A93A)
    d[.closedsky] = MotifDef(fill: "M10 24H70V54H10Z", strokes: [
        ("M10 26H70", w), ("M16 38H64", w), ("M10 50H70", w), ("M24 62V62.5M44 66V66.5", 4), ("M34 70V70.5M56 62V62.5", 4),
    ], color: 0xC7CCD0)

    // — The rest of the year —
    d[.thaw] = MotifDef(fill: "M10 44H34L40 38L46 44H70V66H10Z", strokes: [
        ("M10 44H34L40 38L46 44H70", w), ("M40 38L36 28", w), ("M16 54Q28 50 40 54Q52 58 64 54", w),
        ("M20 64Q32 60 44 64Q54 67 62 64", w), ("M12 20Q28 14 44 20Q52 24 48 28", w),
    ], color: 0xB9CDD6)
    d[.bird] = MotifDef(fill: "M18 46Q30 28 52 34Q64 38 66 44Q50 58 30 54Q22 52 18 46Z", strokes: [
        ("M18 46Q30 28 52 34Q60 36 64 42", w), ("M18 46Q30 56 48 54Q58 52 64 42", w), ("M30 44Q40 36 52 44", w),
        ("M64 42L73 39", w), ("M36 56L34 66M46 56L46 66", w),
    ], color: 0xC9A27A)
    d[.fish] = MotifDef(fill: "M14 40Q36 22 58 40Q36 58 14 40Z", strokes: [
        ("M14 40Q36 22 58 40", w), ("M14 40Q36 58 58 40", w), ("M58 40L70 30V50Z", w), ("M24 38V38.5", 4), ("M8 66H72", w),
    ], color: 0x9DB3BF)
    d[.sprout] = MotifDef(fill: "M14 62Q40 50 66 62Z", strokes: [
        ("M10 62H70", w), ("M40 62V30", w), ("M40 46Q26 44 22 32Q36 32 40 46", w),
        ("M40 36Q52 34 58 22Q44 22 40 36", w), ("M58 62Q58 54 64 50", w),
    ], color: 0xA9BC8E)
    d[.mist] = MotifDef(fill: "M10 32H70V46H10Z", strokes: [
        ("M8 26Q24 22 40 26Q56 30 72 26", w), ("M14 38H62", w), ("M8 50Q24 46 40 50Q56 54 72 50", w),
        ("M20 60H56", w), ("M12 70L28 60L40 66L54 58L70 70", w),
    ], color: 0xD3D6D0)
    d[.insect] = MotifDef(fill: "M40 40Q20 16 12 32Q12 46 40 40ZM40 40Q60 16 68 32Q68 46 40 40Z", strokes: [
        ("M40 40Q20 16 12 32Q12 46 40 40", w), ("M40 40Q60 16 68 32Q68 46 40 40", w),
        ("M40 40Q24 48 28 60Q38 62 40 40Q42 62 52 60Q56 48 40 40", w), ("M40 30V58", w),
        ("M40 30Q36 20 31 17M40 30Q44 20 49 17", w),
    ], color: 0xC8B26A)
    d[.blossom] = MotifDef(fill: circle(40, 40, 20), strokes: [
        (petal(-90), w), (petal(-18), w), (petal(54), w), (petal(126), w), (petal(198), w),
    ], color: 0xE8B4B8)
    d[.thunder] = MotifDef(fill: "M18 34Q18 22 30 24Q36 14 48 20Q62 18 62 32Q64 40 56 40H24Q18 40 18 34Z", strokes: [
        ("M18 34Q18 22 30 24Q36 14 48 20Q62 18 62 32Q64 40 56 40H24Q18 40 18 34Z", w), ("M42 40L34 54H44L38 68", w),
        ("M24 48L20 56", w), ("M58 48L54 56", w), ("M28 62L26 66M54 62L52 66", w),
    ], color: 0xE3C66B)
    d[.pond] = MotifDef(fill: ellipse(40, 54, 28, 10), strokes: [
        (ellipse(40, 54, 28, 10), w), (ellipse(40, 54, 12, 4), w), ("M58 50V20", w), ("M65 52V30", w), ("M58 20Q62 15 59 10", w),
    ], color: 0x9EBAC2)
    d[.sun] = MotifDef(fill: circle(40, 40, 14), strokes: [
        (circle(40, 40, 14), w), ("M40 12V20M40 60V68", w), ("M12 40H20M60 40H68", w),
        ("M20 20L26 26M54 54L60 60", w), ("M60 20L54 26M26 54L20 60", w),
    ], color: 0xE9B56A)
    d[.grain] = MotifDef(fill: "M40 30Q30 26 28 18Q38 20 40 30ZM40 30Q50 26 52 18Q42 20 40 30ZM40 44Q30 40 28 32Q38 34 40 44ZM40 44Q50 40 52 32Q42 34 40 44Z", strokes: [
        ("M40 72V18", w), ("M40 30Q30 26 28 18Q38 20 40 30", w), ("M40 30Q50 26 52 18Q42 20 40 30", w),
        ("M40 44Q30 40 28 32Q38 34 40 44", w), ("M40 44Q50 40 52 32Q42 34 40 44", w),
    ], color: 0xD9BE7C)
    d[.moon] = MotifDef(fill: "M48 14A24 24 0 1 0 48 62A18 18 0 1 1 48 14Z", strokes: [
        ("M48 14A24 24 0 1 0 48 62", w), ("M48 62A18 18 0 1 1 48 14", w), ("M62 22V22.5", 4), ("M68 38V38.5", 4),
        ("M10 70Q40 62 70 70", w),
    ], color: 0xE6DCC2)
    d[.dew] = MotifDef(fill: "M40 18Q54 38 52 46A12 12 0 0 1 28 46Q26 38 40 18Z", strokes: [
        ("M40 18Q54 38 52 46A12 12 0 0 1 28 46Q26 38 40 18Z", w), ("M14 72Q20 56 16 44", w), ("M24 72Q28 62 34 58", w),
        ("M66 72Q60 56 64 44", w), ("M62 24V24.5", 4),
    ], color: 0xBFD0D4)
    return d
}()

/// Parsed, cached paths in the 80×80 drawing space.
private final class MotifCache {
    static let shared = MotifCache()
    private var cache: [MotifKind: (fill: Path, strokes: [(Path, CGFloat)], color: Color)] = [:]
    func get(_ k: MotifKind) -> (fill: Path, strokes: [(Path, CGFloat)], color: Color) {
        if let c = cache[k] { return c }
        let def = defs[k]!
        let v = (SVGPath.parse(def.fill), def.strokes.map { (SVGPath.parse($0.0), $0.1) }, Color(hex: def.color))
        cache[k] = v
        return v
    }
}

struct MotifView: View {
    var kind: MotifKind
    /// Strokes inked so far (0…5). Negative means the season is still to come.
    var inked: Int
    var size: CGFloat

    var body: some View {
        let m = MotifCache.shared.get(kind)
        let scale = size / 80
        let future = inked < 0
        let faint = future ? Color(hex: 0xE4DCCD) : Color(hex: 0xCFC4B0)
        let t = CGAffineTransform(scaleX: scale, y: scale)
        ZStack {
            if inked >= 5 {
                m.fill.applying(t).fill(m.color, style: FillStyle(eoFill: kind == .moon))
            }
            ForEach(Array(m.strokes.enumerated()), id: \.offset) { i, s in
                s.0.applying(t).stroke(inked >= i + 1 ? Color.ink : faint,
                                       style: StrokeStyle(lineWidth: s.1 * scale, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - A small SVG path parser (M L H V Q C A Z, absolute and relative)

enum SVGPath {
    static func parse(_ d: String) -> Path {
        var path = Path()
        var tokens: [String] = []
        var num = ""
        func flush() { if !num.isEmpty { tokens.append(num); num = "" } }
        for ch in d {
            if ch.isLetter && ch != "e" {
                flush(); tokens.append(String(ch))
            } else if ch == "-" {
                if let last = num.last, last == "e" { num.append(ch) } else { flush(); num.append(ch) }
            } else if ch == "," || ch == " " || ch == "\n" {
                flush()
            } else if ch == "." && num.contains(".") {
                flush(); num.append(ch)
            } else {
                num.append(ch)
            }
        }
        flush()

        var i = 0
        var cmd: Character = "M"
        var cur = CGPoint.zero
        var start = CGPoint.zero
        func n() -> CGFloat {
            defer { i += 1 }
            return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0
        }
        func isNum(_ s: String) -> Bool { Double(s) != nil }

        while i < tokens.count {
            if let c = tokens[i].first, tokens[i].count == 1, c.isLetter {
                cmd = c; i += 1
                if cmd == "Z" || cmd == "z" {
                    path.closeSubpath(); cur = start
                    continue
                }
            }
            guard i < tokens.count, isNum(tokens[i]) else { continue }
            let rel = cmd.isLowercase
            let base = rel ? cur : .zero
            switch cmd.uppercased().first! {
            case "M":
                let p = CGPoint(x: base.x + n(), y: base.y + n())
                path.move(to: p); cur = p; start = p
                cmd = rel ? "l" : "L"
            case "L":
                let p = CGPoint(x: base.x + n(), y: base.y + n())
                path.addLine(to: p); cur = p
            case "H":
                let x = (rel ? cur.x : 0) + n()
                cur = CGPoint(x: x, y: cur.y); path.addLine(to: cur)
            case "V":
                let y = (rel ? cur.y : 0) + n()
                cur = CGPoint(x: cur.x, y: y); path.addLine(to: cur)
            case "Q":
                let c = CGPoint(x: base.x + n(), y: base.y + n())
                let p = CGPoint(x: base.x + n(), y: base.y + n())
                path.addQuadCurve(to: p, control: c); cur = p
            case "C":
                let c1 = CGPoint(x: base.x + n(), y: base.y + n())
                let c2 = CGPoint(x: base.x + n(), y: base.y + n())
                let p = CGPoint(x: base.x + n(), y: base.y + n())
                path.addCurve(to: p, control1: c1, control2: c2); cur = p
            case "A":
                let rx = n(), ry = n(), rot = n(), large = n() != 0, sweep = n() != 0
                let p = CGPoint(x: base.x + n(), y: base.y + n())
                addArc(&path, from: cur, to: p, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = p
            default:
                i += 1
            }
        }
        return path
    }

    /// SVG endpoint arc → cubic Béziers.
    private static func addArc(_ path: inout Path, from p0: CGPoint, to p1: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat,
                               rotation: CGFloat, large: Bool, sweep: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 { path.addLine(to: p1); return }
        let phi = rotation * .pi / 180
        let cosP = cos(phi), sinP = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1p = cosP * dx + sinP * dy
        let y1p = -sinP * dx + cosP * dy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 { rx *= sqrt(lambda); ry *= sqrt(lambda) }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coef = sqrt(max(0, num / den))
        if large == sweep { coef = -coef }
        let cxp = coef * (rx * y1p / ry)
        let cyp = coef * -(ry * x1p / rx)
        let cx = cosP * cxp - sinP * cyp + (p0.x + p1.x) / 2
        let cy = sinP * cxp + cosP * cyp + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let a = atan2(ux * vy - uy * vx, ux * vx + uy * vy)
            return a
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var dTheta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }
        let segments = Int(ceil(abs(dTheta) / (.pi / 2)))
        let delta = dTheta / CGFloat(segments)
        let t = 4 / 3 * tan(delta / 4)
        var th = theta1
        func point(_ a: CGFloat) -> CGPoint {
            CGPoint(x: cx + rx * cos(a) * cosP - ry * sin(a) * sinP, y: cy + rx * cos(a) * sinP + ry * sin(a) * cosP)
        }
        func deriv(_ a: CGFloat) -> CGPoint {
            CGPoint(x: -rx * sin(a) * cosP - ry * cos(a) * sinP, y: -rx * sin(a) * sinP + ry * cos(a) * cosP)
        }
        for _ in 0..<segments {
            let a1 = th, a2 = th + delta
            let e1 = point(a1), e2 = point(a2)
            let d1 = deriv(a1), d2 = deriv(a2)
            path.addCurve(to: e2,
                          control1: CGPoint(x: e1.x + t * d1.x, y: e1.y + t * d1.y),
                          control2: CGPoint(x: e2.x - t * d2.x, y: e2.y - t * d2.y))
            th = a2
        }
    }
}
