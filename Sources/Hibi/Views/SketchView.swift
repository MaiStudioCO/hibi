import SwiftUI
import AppKit

/// "Draw with the trackpad" — a small sheet of paper and three inks.
struct SketchSheet: View {
    @Environment(AppModel.self) private var app
    let target: SketchTarget

    @State private var strokes: [SketchStroke] = []
    @State private var current: SketchStroke?
    @State private var ink: UInt32 = 0x1C1A17
    @State private var width: CGFloat = 2.4

    static let canvasSize = CGSize(width: 600, height: 400)
    private let inks: [(UInt32, String)] = [(0x1C1A17, "Ink"), (0xB84A33, "Persimmon"), (0x5E7686, "Indigo"), (0x7C8E6A, "Moss")]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Sketch").font(Typeface.serif(26))
                Spacer()
                Text("Draw with the trackpad or mouse").font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }

            SketchCanvas(strokes: strokes, current: current)
                .frame(width: Self.canvasSize.width, height: Self.canvasSize.height)
                .background(Color.paper)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.hairline))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            if current == nil { current = SketchStroke(points: [v.startLocation], color: ink, width: width) }
                            current?.points.append(v.location)
                        }
                        .onEnded { _ in
                            if let c = current { strokes.append(c) }
                            current = nil
                        }
                )
                .onHover { inside in if inside { NSCursor.crosshair.push() } else { NSCursor.pop() } }

            HStack(spacing: 10) {
                ForEach(inks, id: \.0) { c, name in
                    Button { ink = c } label: {
                        Circle().fill(Color(hex: c)).frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(Color.ivory, lineWidth: ink == c ? 3 : 0))
                            .overlay(Circle().strokeBorder(ink == c ? Color(hex: c) : .clear, lineWidth: 1.5).padding(-3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                }
                Divider().frame(height: 22).padding(.horizontal, 6)
                ForEach([(1.4, "Fine"), (2.4, "Pen"), (5.0, "Brush")], id: \.0) { w, name in
                    Button { width = w } label: {
                        Capsule().fill(Color.ink).frame(width: 22, height: w)
                            .frame(width: 34, height: 28)
                            .background(RoundedRectangle(cornerRadius: 6).fill(width == w ? Color.segment : .clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                }
                Spacer()
                Button("Undo") { _ = strokes.popLast() }
                    .buttonStyle(OutlineButtonStyle())
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(strokes.isEmpty)
                Button("Clear") { strokes.removeAll() }.buttonStyle(OutlineButtonStyle()).disabled(strokes.isEmpty)
            }

            HStack {
                Spacer()
                Button("Cancel") { app.sketchTarget = nil }
                    .buttonStyle(OutlineButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button("Add to page") { save() }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(strokes.isEmpty)
            }
        }
        .padding(28)
        .background(Color.ivory)
        .onAppear { strokes = target.strokes }
    }

    @MainActor
    private func save() {
        let renderer = ImageRenderer(content:
            SketchCanvas(strokes: strokes, current: nil)
                .frame(width: Self.canvasSize.width, height: Self.canvasSize.height)
        )
        renderer.scale = 2
        renderer.isOpaque = false
        guard let cg = renderer.cgImage else { return }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        app.saveSketch(target, strokes: strokes, png: png)
        app.sketchTarget = nil
    }
}

struct SketchCanvas: View {
    var strokes: [SketchStroke]
    var current: SketchStroke?

    var body: some View {
        Canvas { ctx, _ in
            for s in strokes + (current.map { [$0] } ?? []) {
                ctx.stroke(Self.path(s.points), with: .color(Color(hex: s.color)),
                           style: StrokeStyle(lineWidth: s.width, lineCap: .round, lineJoin: .round))
            }
        }
    }

    /// Smooths the points with quadratic curves through their midpoints.
    static func path(_ pts: [CGPoint]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: first)
        if pts.count == 1 { p.addLine(to: CGPoint(x: first.x + 0.1, y: first.y)); return p }
        for i in 1..<pts.count {
            let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
            p.addQuadCurve(to: mid, control: pts[i - 1])
        }
        p.addLine(to: pts[pts.count - 1])
        return p
    }
}
