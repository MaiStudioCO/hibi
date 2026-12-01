import SwiftUI
import AppKit
import ImageIO

// MARK: - Images

final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, NSImage>()

    func image(_ url: URL) -> NSImage? {
        let k = url.path as NSString
        if let i = cache.object(forKey: k) { return i }
        guard let i = NSImage(contentsOf: url) else { return nil }
        cache.setObject(i, forKey: k)
        return i
    }

    func thumbnail(_ url: URL, maxPixel: Int = 400) -> NSImage? {
        let k = "\(url.path)#\(maxPixel)" as NSString
        if let i = cache.object(forKey: k) { return i }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                  kCGImageSourceCreateThumbnailWithTransform: true,
              ] as CFDictionary) else { return nil }
        let i = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache.setObject(i, forKey: k)
        return i
    }

    func forget(_ url: URL) {
        cache.removeObject(forKey: url.path as NSString)
    }
}

/// A photo cropped to fill its frame.
struct ThumbView: View {
    let url: URL
    var maxPixel: Int = 400
    var body: some View {
        GeometryReader { geo in
            if let img = ImageCache.shared.thumbnail(url, maxPixel: maxPixel) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            } else {
                Rectangle().fill(Color.hairline)
            }
        }
    }
}

// MARK: - Waveform

struct Waveform: View {
    var levels: [Float]
    var bars: Int = 56
    var played: Double = 0
    var playedColor: Color = .persimmon
    var idleColor: Color = .barIdle
    var height: CGFloat = 22

    var body: some View {
        let values = levels.bars(bars)
        HStack(alignment: .center, spacing: 2) {
            ForEach(0..<values.count, id: \.self) { i in
                let v = CGFloat(values[i])
                RoundedRectangle(cornerRadius: 2)
                    .fill(Double(i) / Double(values.count) < played ? playedColor : idleColor)
                    .frame(minWidth: 2, maxWidth: .infinity)
                    .frame(height: max(3, (4 + v * 18).rounded()))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The rounded voice-note card: play button, title, length and waveform.
struct VoiceCard: View {
    @Environment(AppModel.self) private var app
    let key: String
    let block: Block

    var body: some View {
        let playing = app.player.playingID == block.id
        let url = block.file.map { app.store.mediaURL($0, in: key) }
        HStack(spacing: 14) {
            Button {
                if let url { app.player.toggle(block.id, url: url) }
            } label: {
                Image(systemName: playing && app.player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 14))
                    .offset(x: playing && app.player.isPlaying ? 0 : 1)
            }
            .buttonStyle(CircleIconButtonStyle(filled: true))
            .accessibilityLabel("Play recording, \(block.title)")

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    TextField("Voice note", text: Binding(
                        get: { block.title },
                        set: { v in app.store.updateBlock(key, block.id) { $0.title = v } }
                    ))
                    .textFieldStyle(.plain)
                    .font(Typeface.sans(13, weight: .medium))
                    .foregroundStyle(Color.ink)
                    Spacer(minLength: 0)
                    Text(block.duration.clock)
                        .font(Typeface.sans(13))
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSoft)
                }
                Waveform(levels: block.levels, played: playing ? app.player.progress : 0)
                    .overlay(GeometryReader { g in
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture(coordinateSpace: .local) { p in
                                guard let url else { return }
                                if !playing { app.player.toggle(block.id, url: url) }
                                app.player.seek(block.id, fraction: max(0, min(1, p.x / max(1, g.size.width))))
                            }
                    })
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: 460, alignment: .leading)
        .background(Capsule().fill(Color.paper))
        .overlay(Capsule().inset(by: 0.5).stroke(Color.hairline, lineWidth: 1))
    }
}

/// The live card shown on the page while recording.
struct RecordingCard: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let r = app.recorder
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.persimmonWash)
                Circle().fill(Color.persimmon).frame(width: 12, height: 12)
                    .shadow(color: Color.persimmon.opacity(0.18), radius: 0, x: 0, y: 0)
                    .overlay(Circle().stroke(Color.persimmon.opacity(0.18), lineWidth: 5).frame(width: 22, height: 22))
                    .opacity(r.state == .paused ? 0.4 : 1)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(r.state == .paused ? "Paused" : "Recording…")
                        .font(Typeface.sans(13, weight: .medium))
                        .foregroundStyle(Color.persimmonDeep)
                    Spacer()
                    Text(r.elapsed.clock).font(Typeface.sans(13)).monospacedDigit().foregroundStyle(Color.inkSoft)
                }
                LiveBars(levels: r.levels)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: 460, alignment: .leading)
        .background(Capsule().fill(Color.paper))
        .overlay(Capsule().inset(by: 0.5).stroke(Color.recordBorder, lineWidth: 1))
    }
}

/// Bars that fill in from the left as you talk.
struct LiveBars: View {
    var levels: [Float]
    var count = 56
    var body: some View {
        let recent = Array(levels.suffix(count))
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                let has = i < recent.count
                RoundedRectangle(cornerRadius: 2)
                    .fill(has ? Color.persimmon : Color.hairline)
                    .frame(minWidth: 2, maxWidth: .infinity)
                    .frame(height: has ? max(3, (4 + CGFloat(recent[i]) * 18).rounded()) : 3)
            }
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }
}

// MARK: - Recording controls (bottom of the page)

struct RecordingControls: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let r = app.recorder
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(Color.recordDot).frame(width: 9, height: 9)
                    .opacity(r.state == .paused ? 0.4 : 1)
                Text(r.elapsed.clock)
                    .font(Typeface.sans(14))
                    .monospacedDigit()
                    .frame(minWidth: 40, alignment: .leading)
                    .padding(.leading, 4)
                Button { app.recorder.togglePause() } label: {
                    Image(systemName: r.state == .paused ? "play.fill" : "pause.fill").font(.system(size: 14))
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.state == .paused ? "Resume recording" : "Pause recording")
                Button { app.discardRecording() } label: {
                    Image(systemName: "trash").font(.system(size: 14))
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Discard recording")
                Button { app.finishRecording() } label: {
                    Text("Done").font(Typeface.sans(14, weight: .medium))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(Capsule().fill(Color.paper))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(Color.paper)
            .padding(.leading, 18)
            .padding([.trailing, .vertical], 6)
            .background(Capsule().fill(Color.ink))

            Text(r.dayKey == app.activeDayKey
                 ? "Keeps recording if you switch pages · Press ⌘R again to stop"
                 : "Recording to \(Fmt.longDay.string(from: DayKey.date(from: r.dayKey ?? "") ?? Date())) · Press ⌘R to stop")
                .font(Typeface.sans(12))
                .foregroundStyle(Color.meta)
        }
    }
}

// MARK: - Misc

struct HairlineDivider: View {
    var color: Color = .hairline
    var body: some View { Rectangle().fill(color).frame(height: 1) }
}

/// Wraps content in a centred column with the page's side padding.
struct PageColumn<Content: View>: View {
    var maxWidth: CGFloat
    var top: CGFloat = 64
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: maxWidth, alignment: .leading)
                .padding(.top, top)
                .padding(.bottom, 56)
                .padding(.horizontal, 32)
                .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.automatic)
    }
}

extension View {
    func cursorPointer() -> some View {
        onHover { inside in if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
    }
}
