import SwiftUI
import AppKit
import LocalAuthentication
import UniformTypeIdentifiers
import Observation

enum Route: Hashable {
    case today
    case day(String)
    case journal
    case season(number: Int, year: Int)
    case search
    case settings
}

enum JournalTab: String, CaseIterable {
    case list, calendar, seasons, photos
}

enum BackupFrequency: String, CaseIterable {
    case weekly, daily, manual
    var label: String {
        switch self {
        case .weekly: return "Every week"
        case .daily: return "Every day"
        case .manual: return "Only when I ask"
        }
    }
    var interval: TimeInterval? {
        switch self {
        case .weekly: return 7 * 86_400
        case .daily: return 86_400
        case .manual: return nil
        }
    }
}

struct SketchTarget: Identifiable {
    let id = UUID()
    let dayKey: String
    let blockID: UUID?
    let strokes: [SketchStroke]
}

@MainActor
@Observable
final class AppModel {
    let store = JournalStore()
    let recorder = Recorder()
    let player = Player()
    let updater = Updater()
    let transcriber = Transcriber()
    let meaning = MeaningSearch()

    var route: Route = .today
    /// Where "back" goes from a day page opened from the journal, search or a season.
    var returnRoute: Route?
    var journalTab: JournalTab = .list
    var calendarMonth: Date = Date()
    var todayKey: String = DayKey.today
    var locked = false
    var addMenuOpen = false
    var sketchTarget: SketchTarget?
    var searchQuery = ""
    var focusToken = 0
    var message: String?
    var passwordPrompt: PasswordPrompt?
    var promptText: String?

    // Backup status
    var backupRunning = false
    var backupError: String?

    // MARK: Settings (kept in UserDefaults)

    private let d = UserDefaults.standard

    var lockEnabled: Bool { didSet { d.set(lockEnabled, forKey: "lockEnabled") } }
    /// Minutes away before locking again; -1 = only when quitting.
    var lockAfter: Int { didSet { d.set(lockAfter, forKey: "lockAfter") } }
    var menuBarCapture: Bool { didSet { d.set(menuBarCapture, forKey: "menuBarCapture"); configureHotKey() } }
    var ritualFavorites: Bool { didSet { d.set(ritualFavorites, forKey: "ritualFavorites") } }
    var ritualPrompts: Bool { didSet { d.set(ritualPrompts, forKey: "ritualPrompts") } }
    var ritualOnThisDay: Bool { didSet { d.set(ritualOnThisDay, forKey: "ritualOnThisDay") } }
    var ritualPhotoSpread: Bool { didSet { d.set(ritualPhotoSpread, forKey: "ritualPhotoSpread") } }
    var ritualSeasons: Bool { didSet { d.set(ritualSeasons, forKey: "ritualSeasons") } }
    var backupFolderPath: String? { didSet { d.set(backupFolderPath, forKey: "backupFolder") } }
    var backupFrequency: BackupFrequency { didSet { d.set(backupFrequency.rawValue, forKey: "backupFrequency") } }
    var lastBackup: Date? { didSet { d.set(lastBackup, forKey: "lastBackup") } }

    @ObservationIgnored private var resignedAt: Date?
    @ObservationIgnored private var hotKey: HotKey?
    @ObservationIgnored private var hotKeyRecording = false
    @ObservationIgnored private var timers: [Timer] = []

    init() {
        lockEnabled = d.object(forKey: "lockEnabled") as? Bool ?? false
        lockAfter = d.object(forKey: "lockAfter") as? Int ?? 5
        menuBarCapture = d.object(forKey: "menuBarCapture") as? Bool ?? false
        ritualFavorites = d.object(forKey: "ritualFavorites") as? Bool ?? true
        ritualPrompts = d.object(forKey: "ritualPrompts") as? Bool ?? false
        ritualOnThisDay = d.object(forKey: "ritualOnThisDay") as? Bool ?? false
        ritualPhotoSpread = d.object(forKey: "ritualPhotoSpread") as? Bool ?? false
        ritualSeasons = d.object(forKey: "ritualSeasons") as? Bool ?? true
        backupFolderPath = d.string(forKey: "backupFolder")
        backupFrequency = BackupFrequency(rawValue: d.string(forKey: "backupFrequency") ?? "") ?? .weekly
        lastBackup = d.object(forKey: "lastBackup") as? Date
        locked = lockEnabled
        transcriber.store = store
        meaning.store = store
        store.onChange = { [weak self] _ in self?.meaning.noteChanged() }

        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resignedAt = Date(); self?.store.flush() }
        }
        nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.didBecomeActive() }
        }
        nc.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.willTerminate() }
        }

        let minute = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.everyMinute() }
        }
        minute.tolerance = 10 // lets macOS fold this into other wake-ups
        RunLoop.main.add(minute, forMode: .common)
        timers.append(minute)

        configureHotKey()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.transcriber.start()
            self?.meaning.start()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.runScheduledBackupIfDue()
            self?.updater.checkIfDue()
        }
    }

    // MARK: Navigation

    var activeDayKey: String {
        if case .day(let k) = route { return k }
        return todayKey
    }

    func go(_ r: Route) {
        if case .day(let k) = r, k == todayKey { route = .today; returnRoute = nil; return }
        if case .day = r {
            if case .day = route {} else { returnRoute = route }
        } else {
            returnRoute = nil
        }
        addMenuOpen = false
        route = r
    }

    func openToday() {
        route = .today
        returnRoute = nil
        focusToken += 1
    }

    func openSearch() {
        route = .search
        focusToken += 1
    }

    // MARK: Lifecycle

    private func didBecomeActive() {
        refreshToday()
        guard lockEnabled, !locked, lockAfter >= 0, let r = resignedAt else { return }
        if Date().timeIntervalSince(r) >= Double(lockAfter) * 60 { locked = true }
    }

    private func everyMinute() {
        refreshToday()
        runScheduledBackupIfDue()
        updater.checkIfDue()
    }

    private func refreshToday() {
        let now = DayKey.today
        if now != todayKey { todayKey = now }
    }

    private func willTerminate() {
        if recorder.isActive { finishRecording() }
        store.flush()
        meaning.shutdown()
    }

    // MARK: Lock

    func lockNow() {
        guard lockEnabled else { return }
        store.flush()
        locked = true
    }

    func unlock() {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            locked = false
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "open your journal") { ok, _ in
            DispatchQueue.main.async { if ok { self.locked = false; self.focusToken += 1 } }
        }
    }

    // MARK: Recording

    func toggleRecording() {
        if recorder.isActive { finishRecording() } else { startRecording(to: activeDayKey) }
    }

    func startRecording(to key: String) {
        guard !locked else { return }
        player.stop()
        Task { await recorder.start(dayKey: key); if let e = recorder.lastError { message = e; recorder.lastError = nil } }
    }

    func finishRecording(title: String = "Voice note") {
        guard let r = recorder.finish() else { return }
        if r.duration < 0.6 { try? FileManager.default.removeItem(at: r.url); return }
        do {
            let name = try store.importFile(from: r.url, prefix: "voice", ext: "m4a", into: r.day)
            try? FileManager.default.removeItem(at: r.url)
            var b = Block(kind: .voice, time: r.started)
            b.file = name
            b.title = title
            b.duration = r.duration
            b.levels = r.levels.bars(120)
            store.append(b, to: r.day)
            transcriber.enqueue(r.day, b.id)
        } catch {
            message = "Couldn’t save the recording."
        }
    }

    func discardRecording() { recorder.discard() }

    // MARK: Hold-to-talk (⌥ Space)

    func configureHotKey() {
        hotKey?.unregister()
        hotKey = nil
        guard menuBarCapture else { return }
        hotKey = HotKey(onPress: { [weak self] in
            guard let self, !self.locked, !self.recorder.isActive else { return }
            self.hotKeyRecording = true
            NSSound(named: "Tink")?.play()
            self.startRecording(to: self.todayKey)
        }, onRelease: { [weak self] in
            guard let self, self.hotKeyRecording else { return }
            self.hotKeyRecording = false
            // Give the recorder a moment if the key was tapped very quickly.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                guard self.recorder.isActive else { return }
                self.finishRecording()
                NSSound(named: "Pop")?.play()
            }
        })
    }

    // MARK: Adding things to a page

    func addPhotoFromPanel() {
        addMenuOpen = false
        let key = activeDayKey
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.message = "Choose photos for \(Fmt.longDay.string(from: DayKey.date(from: key) ?? Date()))"
        panel.begin { [weak self] resp in
            guard resp == .OK, let self else { return }
            MainActor.assumeIsolated { self.addPhotos(panel.urls, to: key) }
        }
    }

    func addPhotos(_ urls: [URL], to key: String) {
        for url in urls {
            guard let img = NSImage(contentsOf: url) else { continue }
            addPhoto(img, to: key)
        }
    }

    func addPhoto(_ image: NSImage, to key: String) {
        guard let name = store.importPhoto(image, into: key) else { message = "Couldn’t add that photo."; return }
        var b = Block(kind: .photo)
        b.file = name
        store.append(b, to: key)
    }

    func addNote() {
        addMenuOpen = false
        store.append(Block(kind: .note), to: activeDayKey)
    }

    func openSketch(blockID: UUID? = nil, in key: String? = nil) {
        addMenuOpen = false
        let k = key ?? activeDayKey
        let strokes = blockID.flatMap { id in store.entry(k).blocks.first { $0.id == id }?.strokes } ?? []
        sketchTarget = SketchTarget(dayKey: k, blockID: blockID, strokes: strokes)
    }

    func saveSketch(_ target: SketchTarget, strokes: [SketchStroke], png: Data) {
        guard !strokes.isEmpty else { return }
        guard let name = try? store.writeData(png, prefix: "sketch", ext: "png", into: target.dayKey) else { return }
        if let id = target.blockID {
            let old = store.entry(target.dayKey).blocks.first { $0.id == id }?.file
            store.updateBlock(target.dayKey, id) { b in b.file = name; b.strokes = strokes }
            if let old { try? FileManager.default.removeItem(at: store.mediaURL(old, in: target.dayKey)) }
        } else {
            var b = Block(kind: .sketch)
            b.file = name
            b.strokes = strokes
            store.append(b, to: target.dayKey)
        }
    }

    // MARK: Backup

    var backupFolder: URL? { backupFolderPath.map { URL(fileURLWithPath: $0, isDirectory: true) } }

    func chooseBackupFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use this folder"
        panel.message = "Choose where Hibi saves encrypted backups — an external drive is a good place."
        panel.begin { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            MainActor.assumeIsolated { self?.backupFolderPath = url.path }
        }
    }

    func backupNow() {
        guard backupFolder != nil else { chooseBackupFolder(); return }
        if let pw = BackupKeychain.load() {
            performBackup(password: pw)
        } else {
            passwordPrompt = .newBackupPassword
        }
    }

    func setBackupPassword(_ pw: String) {
        BackupKeychain.save(pw)
        performBackup(password: pw)
    }

    private func runScheduledBackupIfDue() {
        guard !backupRunning, let interval = backupFrequency.interval, let folder = backupFolder,
              FileManager.default.fileExists(atPath: folder.path), BackupKeychain.exists else { return }
        if let last = lastBackup, Date().timeIntervalSince(last) < interval { return }
        guard let pw = BackupKeychain.load() else { return }
        performBackup(password: pw, quiet: true)
    }

    private func performBackup(password: String, quiet: Bool = false) {
        guard let folder = backupFolder, !backupRunning else { return }
        store.flush()
        backupRunning = true
        backupError = nil
        let journal = JournalStore.journalDir
        Task.detached(priority: .utility) {
            let result = Result { try Backup.create(journal: journal, folder: folder, password: password) }
            await MainActor.run {
                self.backupRunning = false
                switch result {
                case .success: self.lastBackup = Date()
                case .failure(let e):
                    self.backupError = e.localizedDescription
                    if !quiet { self.message = e.localizedDescription }
                }
            }
        }
    }

    func restoreFromBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: Backup.fileExtension) ?? .data]
        panel.directoryURL = backupFolder
        panel.message = "Choose a Hibi backup to restore."
        panel.begin { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            MainActor.assumeIsolated { self?.passwordPrompt = .restore(url) }
        }
    }

    func restore(_ file: URL, password: String) {
        store.flush()
        player.stop()
        let fm = FileManager.default
        do {
            let restored = try Backup.open(file, password: password)
            let stamp = Fmt.backupStamp(Date()).replacingOccurrences(of: ":", with: ".")
            let kept = JournalStore.supportDir.appendingPathComponent("Journal before restore \(stamp)", isDirectory: true)
            if fm.fileExists(atPath: JournalStore.journalDir.path) {
                try fm.moveItem(at: JournalStore.journalDir, to: kept)
            }
            try fm.moveItem(at: restored, to: JournalStore.journalDir)
            store.reload()
            meaning.refresh()
            message = "Restored. Your previous journal was kept in “\(kept.lastPathComponent)”."
            openToday()
        } catch {
            message = error.localizedDescription
        }
    }

    // MARK: Prompts ritual

    static let prompts = [
        "What did the light look like today?",
        "What is one small thing you want to remember from today?",
        "Who did you talk to today, and what stayed with you?",
        "What did you eat that you’d happily eat again?",
        "What sound do you keep hearing lately?",
        "What made you slow down today?",
        "What are you looking forward to this week?",
        "Describe the view from where you are sitting.",
        "What did your hands do today?",
        "What would you like to tell yourself a year from now?",
        "What was the weather inside you today?",
        "Something you noticed on the way somewhere.",
        "A conversation you’d like to continue.",
        "What felt easy today?",
        "What are you reading, watching or listening to?",
        "Which part of today would you happily repeat?",
        "What smelled like a season changing?",
        "A kindness, given or received.",
    ]

    func newPrompt() {
        var p = Self.prompts.randomElement()!
        while p == promptText { p = Self.prompts.randomElement()! }
        promptText = p
    }
}

enum PasswordPrompt: Identifiable {
    case newBackupPassword
    case restore(URL)
    var id: String {
        switch self {
        case .newBackupPassword: return "new"
        case .restore(let u): return "restore-" + u.path
        }
    }
}
