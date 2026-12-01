import SwiftUI
import AppKit
import CoreText

@main
struct HibiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app: AppModel

    init() {
        Self.handOffToRunningCopy()
        FontLoader.registerBundledFonts()
        NSApplication.shared.appearance = NSAppearance(named: .aqua)
        _app = State(initialValue: AppModel())
    }

    /// Two Hibis writing the same journal could overwrite each other's edits, so a second copy
    /// (say, another Hibi.app elsewhere on disk) brings the running one forward and quits.
    /// Test runs with their own HIBI_DATA_DIR are left alone.
    private static func handOffToRunningCopy() {
        guard ProcessInfo.processInfo.environment["HIBI_DATA_DIR"] == nil,
              let id = Bundle.main.bundleIdentifier else { return }
        let me = ProcessInfo.processInfo.processIdentifier
        guard let other = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .first(where: { $0.processIdentifier != me && !$0.isTerminated }) else { return }
        other.activate()
        exit(0)
    }

    var body: some Scene {
        Window("Hibi", id: "main") {
            RootView()
                .environment(app)
                .frame(minWidth: 940, minHeight: 640)
        }
        .defaultSize(width: 1280, height: 860)
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        .commands { HibiCommands(app: app) }

        MenuBarExtra(isInserted: Binding(get: { app.menuBarCapture }, set: { app.menuBarCapture = $0 })) {
            MenuBarCaptureView().environment(app)
        } label: {
            Image(systemName: app.recorder.isActive ? "record.circle.fill" : "mic")
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !UserDefaults.standard.bool(forKey: "menuBarCapture")
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        ZStack {
            HStack(spacing: 0) {
                SidebarView()
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.ivory)
                    .contentShape(Rectangle())
                    .onTapGesture { if app.addMenuOpen { app.addMenuOpen = false } }
            }
            if app.locked {
                LockView().transition(.opacity)
            }
        }
        .background(Color.ivory)
        .foregroundStyle(Color.ink)
        .tint(Color.persimmon)
        .environment(\.colorScheme, .light)
        .ignoresSafeArea(.container, edges: .top)
        .sheet(item: $app.sketchTarget) { t in SketchSheet(target: t).environment(app) }
        .sheet(item: $app.passwordPrompt) { p in PasswordSheet(prompt: p).environment(app) }
        .alert("Hibi", isPresented: Binding(get: { app.message != nil }, set: { if !$0 { app.message = nil } })) {
            Button("OK") { app.message = nil }
        } message: {
            Text(app.message ?? "")
        }
        .animation(.easeOut(duration: 0.2), value: app.locked)
        .task { SnapshotTour.runIfRequested(app) }
    }

    @ViewBuilder
    private var content: some View {
        switch app.route {
        case .today: DayPageView(key: app.todayKey).id(app.todayKey)
        case .day(let k): DayPageView(key: k).id(k)
        case .journal: JournalView()
        case .season(let n, let y): SeasonSpreadView(number: n, year: y).id("\(y)-\(n)")
        case .search: SearchView()
        case .settings: SettingsView()
        }
    }
}

struct HibiCommands: Commands {
    let app: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Entry") {
            Button(app.recorder.isActive ? "Stop recording" : "Record") { app.toggleRecording() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(app.locked)
            Divider()
            Button("Add photo…") { app.addPhotoFromPanel() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(app.locked || !isOnPage)
            Button("Add sketch…") { app.openSketch() }
                .keyboardShortcut("k", modifiers: [.command, .shift])
                .disabled(app.locked || !isOnPage)
            Button("Add quick note") { app.addNote() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(app.locked || !isOnPage)
        }
        CommandGroup(after: .sidebar) {
            Button("Today") { app.openToday() }.keyboardShortcut("0", modifiers: .command)
            Button("Journal") { app.go(.journal) }.keyboardShortcut("1", modifiers: .command)
            Button("Search") { app.openSearch() }.keyboardShortcut("f", modifiers: .command)
            Divider()
            Button("Lock journal") { app.lockNow() }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(!app.lockEnabled)
        }
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { app.go(.settings) }.keyboardShortcut(",", modifiers: .command)
        }
        CommandGroup(after: .appInfo) {
            Button("Check for updates…") {
                app.go(.settings)
                Task { await app.updater.check() }
            }
        }
    }

    private var isOnPage: Bool {
        switch app.route {
        case .today, .day: return true
        default: return false
        }
    }
}

enum FontLoader {
    /// Registers the fonts shipped in Hibi.app/Contents/Resources/Fonts.
    static func registerBundledFonts() {
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
            // Running from `swift run`: fall back to the repo's Resources folder.
            URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent("Resources/Fonts"),
        ].compactMap { $0 }
        for dir in candidates {
            guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            let fonts = files.filter { ["ttf", "otf"].contains($0.pathExtension.lowercased()) }
            guard !fonts.isEmpty else { continue }
            CTFontManagerRegisterFontURLs(fonts as CFArray, .process, true, nil)
            break
        }
        Typeface.refresh()
    }
}
