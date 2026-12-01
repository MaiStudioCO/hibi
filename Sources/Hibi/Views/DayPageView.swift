import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// A day's page: Today, or any day opened from the journal.
struct DayPageView: View {
    @Environment(AppModel.self) private var app
    let key: String

    @State private var showTitle = false
    @State private var dropTargeted = false
    @State private var confirmDelete = false
    @State private var slash = SlashMenu()
    @FocusState private var titleFocused: Bool

    private var isToday: Bool { key == app.todayKey }
    private var date: Date { DayKey.date(from: key) ?? Date() }

    var body: some View {
        let entry = app.store.entry(key)
        let withGutter = entry.blocks.filter { !$0.isEmpty }.count > 1 || entry.blocks.contains { $0.kind != .text }

        VStack(spacing: 0) {
            topBar(entry)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if withGutter {
                            gutterRow(time: nil) { header(entry) }
                        } else {
                            header(entry)
                        }
                        titleField(entry, large: withGutter)
                            .padding(.leading, withGutter ? 80 : 0)
                        blocks(entry, gutter: withGutter)
                        if app.recorder.isActive && app.recorder.dayKey == key {
                            gutterRow(time: withGutter ? (app.recorder.startedAt.map { Fmt.time.string(from: $0) } ?? "") : nil, gutter: withGutter) {
                                RecordingCard()
                            }
                            .padding(.top, 36)
                            .id("recording")
                        }
                        extras(entry)
                            .padding(.leading, withGutter ? 80 : 0)
                        Color.clear.frame(height: 1).id("end")
                    }
                    .frame(maxWidth: withGutter ? 680 : 600, alignment: .leading)
                    .padding(.top, withGutter ? 72 : 88)
                    .padding(.bottom, 40)
                    .padding(.horizontal, 32)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: app.recorder.isActive) { _, active in
                    if active { withAnimation { proxy.scrollTo("recording", anchor: .bottom) } }
                }
                .onChange(of: entry.blocks.count) { old, new in
                    if new > old { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
                }
            }
            bottomBar
        }
        .overlay(alignment: .topLeading) {
            if slash.isOpen {
                GeometryReader { geo in
                    let origin = slash.menuOrigin(in: geo.frame(in: .global), bottomInset: 104)
                    SlashMenuView(menu: slash)
                        .offset(x: origin.x, y: origin.y)
                }
                .transition(.opacity)
            }
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.persimmon, style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.persimmonWash.opacity(0.35)))
                    .overlay(Text("Drop photos onto \(isToday ? "today" : Fmt.longDay.string(from: date))")
                        .font(Typeface.serif(22, italic: true)).foregroundStyle(Color.persimmonDeep))
                    .padding(16)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $dropTargeted) { providers in
            handleDrop(providers); return true
        }
        .onReceive(NotificationCenter.default.publisher(for: .hibiPasteImages)) { n in
            for img in (n.object as? [NSImage]) ?? [] { app.addPhoto(img, to: key) }
        }
        .task(id: key) {
            showTitle = false
            slash.close()
            slash.onPick = { run($0) }
            app.store.ensureTrailingText(key)
        }
        .onDisappear { slash.close() }
        .alert("Delete this day?", isPresented: $confirmDelete) {
            Button("Move to Trash", role: .destructive) {
                app.store.deleteDay(key)
                if let r = app.returnRoute { app.go(r) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Everything on \(Fmt.longDay.string(from: date)) — writing, photos, voice notes and sketches — goes to the Trash.")
        }
    }

    // MARK: Top bar

    private func topBar(_ entry: Entry) -> some View {
        HStack(spacing: 8) {
            if !isToday || app.returnRoute != nil {
                Button {
                    app.go(app.returnRoute ?? .journal)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                        Text(backLabel).font(Typeface.sans(13, weight: .medium))
                    }
                    .foregroundStyle(Color.ink2)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
            if entry.hasContent {
                Text("Saved").font(Typeface.sans(12)).foregroundStyle(Color.meta)
            }
            if app.ritualFavorites && entry.hasContent {
                Button {
                    app.store.update(key) { $0.favorite.toggle() }
                } label: {
                    Image(systemName: entry.favorite ? "star.fill" : "star")
                        .font(.system(size: 15))
                        .foregroundStyle(entry.favorite ? Color.persimmon : Color.inkSoft)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(entry.favorite ? "Remove from favorites" : "Add to favorites")
            }
            Menu {
                Button("Add a title") { showTitle = true }
                    .disabled(!entry.title.isEmpty)
                Button("Show in Finder") {
                    let dir = app.store.folder(for: key)
                    if FileManager.default.fileExists(atPath: dir.path) {
                        NSWorkspace.shared.activateFileViewerSelecting([dir])
                    } else {
                        NSWorkspace.shared.open(JournalStore.journalDir)
                    }
                }
                Divider()
                Button("Delete this day…", role: .destructive) { confirmDelete = true }
                    .disabled(!entry.hasContent)
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 16)).foregroundStyle(Color.inkSoft)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 44, height: 44)
            .accessibilityLabel("Entry options")
        }
        .padding(.horizontal, 32)
        .frame(height: 56)
    }

    private var backLabel: String {
        switch app.returnRoute {
        case .search: return "Search"
        case .season: return "Season"
        case .today: return "Today"
        default: return "Journal"
        }
    }

    // MARK: Header

    private func header(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 22) {
                Text(Fmt.dayNum.string(from: date))
                    .font(Typeface.mincho(112))
                    .tracking(-3.3)
                    .foregroundStyle(Color.ink)
                    .padding(.bottom, -14)
                VStack(alignment: .leading, spacing: 8) {
                    Text(Fmt.weekday.string(from: date)).trackedCaps()
                    Text(Fmt.monthYear.string(from: date)).font(Typeface.serif(24, italic: true))
                }
                Spacer(minLength: 0)
            }
            .overlay(alignment: .bottomTrailing) {
                VerticalText(text: JapaneseDate.line(for: date))
            }
            .padding(.bottom, 30)
            .overlay(alignment: .bottom) { HairlineDivider() }

            if app.ritualSeasons {
                SeasonStrip(dayKey: key)
            }
        }
        .padding(.bottom, app.ritualSeasons ? 40 : 44)
    }

    // MARK: Title

    @ViewBuilder
    private func titleField(_ entry: Entry, large: Bool) -> some View {
        let blank = !entry.hasContent
        if blank || showTitle || !entry.title.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                TextField("", text: Binding(
                    get: { entry.title },
                    set: { v in app.store.update(key) { $0.title = v } }
                ), prompt: Text("Title, if you like").foregroundColor(Color(hex: 0xB3AA9B)))
                .textFieldStyle(.plain)
                .font(Typeface.serif(large ? 38 : 34))
                .tracking(large ? -0.4 : 0)
                .foregroundStyle(Color.ink)
                .focused($titleFocused)
                if entry.title.isEmpty && entry.blocks.allSatisfy(\.isEmpty) {
                    Text("Type / to add a photo, voice note, sketch or note")
                        .font(Typeface.sans(12))
                        .foregroundStyle(Color.meta)
                        .allowsHitTesting(false)
                }
            }
            .padding(.bottom, large ? 44 : 18)
        }
    }

    // MARK: Blocks

    @ViewBuilder
    private func blocks(_ entry: Entry, gutter: Bool) -> some View {
        let lastTextID = entry.blocks.last(where: { $0.kind == .text })?.id
        let blank = !entry.hasContent
        let lastID = entry.blocks.last?.id
        let visible = entry.blocks.filter { !($0.kind == .text && $0.isEmpty && $0.id != lastID) }
        VStack(alignment: .leading, spacing: gutter ? 44 : 28) {
            ForEach(visible) { block in
                let showTime = gutter && !(block.kind == .text && block.isEmpty)
                gutterRow(time: showTime ? Fmt.time.string(from: block.time) : (gutter ? "" : nil), gutter: gutter) {
                    blockView(block, entry: entry, autofocus: isToday && block.id == lastTextID, blank: blank)
                }
                .contextMenu { contextMenu(block) }
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: Block, entry: Entry, autofocus: Bool, blank: Bool) -> some View {
        switch block.kind {
        case .text:
            ZStack(alignment: .topLeading) {
                if blank && block.text.isEmpty {
                    placeholder
                }
                GrowingTextView(
                    text: Binding(
                        get: { block.text },
                        set: { v in
                            app.store.updateBlock(key, block.id) { b in
                                if b.text.isEmpty && !v.isEmpty { b.time = Date() }
                                b.text = v
                            }
                        }),
                    font: Typeface.nsSerif(25),
                    lineHeight: 40,
                    autofocus: autofocus,
                    focusToken: app.focusToken,
                    slash: slash
                )
            }
        case .photo:
            PhotoBlockView(key: key, block: block)
        case .voice:
            VoiceBlockView(key: key, block: block)
        case .sketch:
            SketchBlockView(key: key, block: block)
        case .note:
            NoteBlockView(key: key, block: block)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                Text(app.promptText ?? "Begin anywhere — a sentence, a sound, a picture, a few lines.")
                    .font(Typeface.serif(25, italic: true))
                    .lineSpacing(9)
                    .foregroundStyle(Color.meta)
            }
            .padding(.top, 2)
            .allowsHitTesting(false)
            if app.ritualPrompts {
                Button(app.promptText == nil ? "Ask for a prompt" : "Another question") { app.newPrompt() }
                    .buttonStyle(.plain)
                    .font(Typeface.sans(12, weight: .medium))
                    .foregroundStyle(Color.persimmonDeep)
                    .padding(.top, 70)
            }
        }
    }

    @ViewBuilder
    private func contextMenu(_ block: Block) -> some View {
        switch block.kind {
        case .text:
            EmptyView()
        case .photo:
            Button("Show in Finder") {
                if let f = block.file { NSWorkspace.shared.activateFileViewerSelecting([app.store.mediaURL(f, in: key)]) }
            }
            Button("Delete photo", role: .destructive) { app.store.removeBlock(key, block.id) }
        case .voice:
            Button("Show in Finder") {
                if let f = block.file { NSWorkspace.shared.activateFileViewerSelecting([app.store.mediaURL(f, in: key)]) }
            }
            if app.transcriber.enabled {
                Button(block.transcript == nil ? "Transcribe" : "Transcribe again") {
                    app.store.updateBlock(key, block.id) { $0.transcript = nil }
                    app.transcriber.enqueue(key, block.id)
                }
            }
            if block.transcript != nil {
                Button("Remove transcript") { app.store.updateBlock(key, block.id) { $0.transcript = "" } }
            }
            Divider()
            Button("Delete voice note", role: .destructive) {
                if app.player.playingID == block.id { app.player.stop() }
                app.store.removeBlock(key, block.id)
            }
        case .sketch:
            Button("Edit sketch") { app.openSketch(blockID: block.id, in: key) }
            Button("Delete sketch", role: .destructive) { app.store.removeBlock(key, block.id) }
        case .note:
            Button("Delete note", role: .destructive) { app.store.removeBlock(key, block.id) }
        }
    }

    /// A row with the time in a 64pt gutter on the left (only on mixed pages).
    @ViewBuilder
    private func gutterRow<C: View>(time: String?, gutter: Bool = true, @ViewBuilder content: () -> C) -> some View {
        if gutter, let time {
            HStack(alignment: .top, spacing: 16) {
                Text(time)
                    .font(Typeface.sans(12))
                    .monospacedDigit()
                    .foregroundStyle(Color.meta)
                    .frame(width: 64, alignment: .trailing)
                    .padding(.top, 12)
                content()
            }
        } else if gutter {
            HStack(alignment: .top, spacing: 16) {
                Color.clear.frame(width: 64, height: 1)
                content()
            }
        } else {
            content()
        }
    }

    // MARK: "/" menu

    /// Runs a command picked from the "/" menu: the same actions as the + menu and ⌘R.
    private func run(_ command: SlashCommand) {
        switch command {
        case .title:
            showTitle = true
            DispatchQueue.main.async { titleFocused = true }
        case .photo:
            app.addPhotoFromPanel()
        case .voice:
            if !app.recorder.isActive { app.startRecording(to: key) }
        case .sketch:
            app.openSketch(in: key)
        case .note:
            app.addNote()
        }
    }

    // MARK: Rituals at the foot of the page

    @ViewBuilder
    private func extras(_ entry: Entry) -> some View {
        if app.ritualSeasons && isToday && !entry.hasContent {
            let (season, year) = Seasons.current(for: date)
            let written = Seasons.days(of: season, year: year).filter { app.store.isWritten($0) }.count
            if written < 5 {
                Text("Writing today adds the \((written + 1).ordinalWord) stroke to the drawing.")
                    .font(Typeface.sans(12))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, 28)
            }
        }
        if isToday && app.ritualOnThisDay {
            OnThisDay(dayKey: key).padding(.top, 56)
        }
        if isToday && app.ritualPhotoSpread && DayKey.calendar.component(.day, from: date) == 1 {
            MonthPhotoSpread(dayKey: key).padding(.top, 56)
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        ZStack(alignment: .bottom) {
            if app.recorder.isActive {
                RecordingControls()
                    .padding(.top, 24)
                    .padding(.bottom, 28)
            } else {
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.easeOut(duration: 0.12)) { app.addMenuOpen.toggle() }
                    } label: {
                        Image(systemName: "plus").font(.system(size: 17, weight: .regular))
                            .rotationEffect(.degrees(app.addMenuOpen ? 45 : 0))
                    }
                    .buttonStyle(CircleIconButtonStyle(filled: app.addMenuOpen))
                    .accessibilityLabel(app.addMenuOpen ? "Close add menu" : "Add a photo, sketch or quick note")
                    .overlay(alignment: .bottom) {
                        if app.addMenuOpen {
                            AddMenu()
                                .offset(x: 110, y: -60)
                                .fixedSize()
                                .transition(.opacity.combined(with: .offset(y: 6)))
                        }
                    }
                    .zIndex(2)

                    Button { app.toggleRecording() } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "mic").font(.system(size: 15))
                            Text("Record").font(Typeface.sans(14, weight: .medium))
                            KeyHint(text: "⌘R")
                        }
                        .foregroundStyle(.white)
                        .padding(.leading, 16)
                        .padding(.trailing, 14)
                        .frame(height: 44)
                        .background(Capsule().fill(Color.persimmon))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 24)
                .padding(.bottom, 36)
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Color.ivory.opacity(0), Color.ivory], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35))
        )
        .zIndex(3)
    }

    // MARK: Drop

    private func handleDrop(_ providers: [NSItemProvider]) {
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    DispatchQueue.main.async { app.addPhotos([url], to: key) }
                }
            } else if p.canLoadObject(ofClass: NSImage.self) {
                _ = p.loadObject(ofClass: NSImage.self) { img, _ in
                    guard let img = img as? NSImage else { return }
                    DispatchQueue.main.async { app.addPhoto(img, to: key) }
                }
            }
        }
    }
}

// MARK: - Add menu

struct AddMenu: View {
    @Environment(AppModel.self) private var app
    @State private var hovered: Int? = 0

    var body: some View {
        VStack(spacing: 2) {
            item(0, icon: "photo", title: "Photo", sub: "From Photos, Finder or a drag", key: "⌘⇧P") { app.addPhotoFromPanel() }
            item(1, icon: "scribble", title: "Sketch", sub: "Draw with the trackpad", key: "⌘⇧K") { app.openSketch() }
            item(2, icon: "note.text", title: "Quick note", sub: "A small inset on the page", key: "⌘⇧N") { app.addNote() }
        }
        .padding(6)
        .frame(width: 264)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
        .shadow(color: Color.ink.opacity(0.14), radius: 18, y: 14)
        .shadow(color: Color.ink.opacity(0.06), radius: 1, y: 1)
    }

    private func item(_ i: Int, icon: String, title: String, sub: String, key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 16)).frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typeface.sans(14, weight: .medium))
                    Text(sub).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
                }
                Spacer()
                Text(key).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(RoundedRectangle(cornerRadius: 8).fill(hovered == i ? Color.menuHover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { if $0 { hovered = i } }
    }
}

// MARK: - Block views

struct PhotoBlockView: View {
    @Environment(AppModel.self) private var app
    let key: String
    let block: Block

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let f = block.file, let img = ImageCache.shared.image(app.store.mediaURL(f, in: key)) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 640, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .onTapGesture(count: 2) { NSWorkspace.shared.open(app.store.mediaURL(f, in: key)) }
            }
            TextField("Add a caption", text: Binding(
                get: { block.caption },
                set: { v in app.store.updateBlock(key, block.id) { $0.caption = v } }
            ))
            .textFieldStyle(.plain)
            .font(Typeface.serif(16, italic: true))
            .foregroundStyle(Color.inkSoft)
        }
    }
}

/// A voice note with its transcript underneath.
struct VoiceBlockView: View {
    @Environment(AppModel.self) private var app
    let key: String
    let block: Block

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VoiceCard(key: key, block: block)
            if app.transcriber.active.contains(block.id) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini)
                    Text(transcribingLabel)
                        .font(Typeface.serif(16, italic: true))
                        .foregroundStyle(Color.meta)
                }
                .padding(.leading, 18)
            } else if let t = block.transcript, !t.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(["Transcript", Transcriber.languageName(block.transcriptLanguage)].compactMap { $0 }.joined(separator: " · "))
                        .trackedCaps(11, color: .inkSoft, tracking: 0.14)
                    GrowingTextView(
                        text: Binding(get: { block.transcript ?? "" },
                                      set: { v in app.store.updateBlock(key, block.id) { $0.transcript = v } }),
                        font: Typeface.nsSerif(18),
                        lineHeight: 28,
                        color: NSColor(srgbRed: 0x3D / 255, green: 0x38 / 255, blue: 0x32 / 255, alpha: 1)
                    )
                }
                .padding(.leading, 18)
                .overlay(alignment: .leading) { Rectangle().fill(Color.hairline).frame(width: 1).padding(.vertical, 2) }
                .padding(.leading, 21)
            }
        }
    }

    private var transcribingLabel: String {
        switch app.transcriber.state {
        case .downloading(let f): return "Waiting for the transcription model… \(Int(f * 100))%"
        case .preparing: return "Getting ready to transcribe…"
        case .failed: return "Transcription is paused — see Settings."
        default: return app.transcriber.current == block.id ? "Transcribing…" : "Waiting to transcribe…"
        }
    }
}

struct SketchBlockView: View {
    @Environment(AppModel.self) private var app
    let key: String
    let block: Block

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let f = block.file, let img = ImageCache.shared.image(app.store.mediaURL(f, in: key)) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 520, alignment: .leading)
                    .onTapGesture(count: 2) { app.openSketch(blockID: block.id, in: key) }
                    .help("Double-click to edit")
            }
            Text("Sketch").font(Typeface.sans(12)).foregroundStyle(Color.meta)
        }
    }
}

struct NoteBlockView: View {
    @Environment(AppModel.self) private var app
    let key: String
    let block: Block

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick note").trackedCaps(11, color: .persimmonDeep, tracking: 0.16)
            ZStack(alignment: .topLeading) {
                if block.text.isEmpty {
                    Text("A small thing to remember…")
                        .font(Typeface.sans(15))
                        .foregroundStyle(Color.persimmonDeep.opacity(0.45))
                        .allowsHitTesting(false)
                }
                GrowingTextView(
                    text: Binding(get: { block.text },
                                  set: { v in app.store.updateBlock(key, block.id) { $0.text = v } }),
                    font: Typeface.nsSans(15),
                    lineHeight: 22.5,
                    autofocus: block.text.isEmpty
                )
            }
        }
        .padding(EdgeInsets(top: 16, leading: 18, bottom: 18, trailing: 18))
        .frame(width: 280, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 4).fill(Color.persimmonWash))
        .shadow(color: Color.ink.opacity(0.06), radius: 1, y: 1)
    }
}
