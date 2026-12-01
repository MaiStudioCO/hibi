import SwiftUI

/// The menu-bar panel: catch a thought without opening the journal.
struct MenuBarCaptureView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openWindow) private var openWindow
    @State private var line = ""

    var body: some View {
        let today = app.store.entry(app.todayKey)
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Hibi").font(Typeface.serif(19, weight: .medium))
                    Text("日々").font(Typeface.mincho(12)).foregroundStyle(Color.persimmon)
                }
                Spacer()
                Text(Fmt.longDay.string(from: Date())).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }

            if app.locked {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Your journal is locked.").font(Typeface.serif(17, italic: true)).foregroundStyle(Color.ink2)
                    Button("Unlock") { app.unlock() }.buttonStyle(InkButtonStyle())
                }
            } else {
                HStack(spacing: 16) {
                    Button {
                        if app.recorder.isActive { app.finishRecording() } else { app.startRecording(to: app.todayKey) }
                    } label: {
                        Image(systemName: app.recorder.isActive ? "stop.fill" : "mic.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.white)
                            .frame(width: 64, height: 64)
                            .background(Circle().fill(Color.persimmon))
                            .overlay(Circle().stroke(Color.persimmon.opacity(0.14), lineWidth: 6).padding(-3))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(app.recorder.isActive ? "Stop recording" : "Start recording")

                    VStack(alignment: .leading, spacing: 4) {
                        if app.recorder.isActive {
                            Text("Recording… \(app.recorder.elapsed.clock)").font(Typeface.sans(15, weight: .medium))
                                .foregroundStyle(Color.persimmonDeep)
                            LiveBars(levels: app.recorder.levels, count: 28)
                        } else {
                            Text("Catch a thought").font(Typeface.sans(15, weight: .medium))
                            (Text("Or hold ") + Text("⌥ Space").fontWeight(.semibold).foregroundColor(.ink) + Text(" anywhere. It lands on today’s page."))
                                .font(Typeface.sans(12))
                                .lineSpacing(2)
                                .foregroundStyle(Color.inkSoft)
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.persimmonWash))

                VStack(alignment: .leading, spacing: 6) {
                    Text("Or a line").trackedCaps(11, color: .inkSoft, tracking: 0.14)
                    TextField("Type, then press Return", text: $line)
                        .textFieldStyle(.plain)
                        .font(Typeface.serif(16))
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.border))
                        .onSubmit {
                            let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            app.store.appendLine(t, to: app.todayKey)
                            line = ""
                        }
                }

                let caught = today.blocks.filter { $0.kind == .voice && $0.file != nil }
                if !caught.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Caught today").trackedCaps(11, color: .inkSoft, tracking: 0.14)
                        VStack(spacing: 0) {
                            ForEach(Array(caught.suffix(4).enumerated()), id: \.element.id) { i, b in
                                Button {
                                    if let f = b.file { app.player.toggle(b.id, url: app.store.mediaURL(f, in: app.todayKey)) }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: app.player.playingID == b.id && app.player.isPlaying ? "pause.fill" : "play.fill")
                                            .font(.system(size: 10)).frame(width: 16)
                                        Text(menuTitle(b)).font(Typeface.sans(13)).lineLimit(1)
                                        Spacer()
                                        Text("\(b.duration.clock) · \(Fmt.time.string(from: b.time))")
                                            .font(Typeface.sans(12)).monospacedDigit().foregroundStyle(Color.inkSoft)
                                    }
                                    .frame(minHeight: 40)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .overlay(alignment: .bottom) {
                                    if i < min(caught.count, 4) - 1 { Rectangle().fill(Color.rowRule).frame(height: 1) }
                                }
                            }
                        }
                    }
                }
            }

            Button {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main")
                app.openToday()
            } label: {
                HStack {
                    Text("Open today’s page").font(Typeface.sans(13, weight: .medium))
                    Spacer()
                    Text("⌘0").font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
                }
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay(alignment: .top) { HairlineDivider() }
        }
        .foregroundStyle(Color.ink)
        .padding(18)
        .frame(width: 340)
        .background(Color.paper)
        .environment(\.colorScheme, .light)
    }
}

private func menuTitle(_ b: Block) -> String {
    let generic = b.title.isEmpty || b.title == "Voice note"
    if generic, let t = b.transcript, !t.isEmpty { return t }
    return b.title.isEmpty ? "Voice note" : b.title
}

struct LockView: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 22) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Hibi").font(Typeface.serif(44, weight: .medium))
                Text("日々").font(Typeface.mincho(20)).foregroundStyle(Color.persimmon)
            }
            Text("Your journal is locked.").font(Typeface.serif(20, italic: true)).foregroundStyle(Color.ink2)
            Button {
                app.unlock()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "touchid")
                    Text("Unlock")
                }
            }
            .buttonStyle(InkButtonStyle(height: 44))
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.ivory)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { if NSApp.isActive { app.unlock() } } }
    }
}
