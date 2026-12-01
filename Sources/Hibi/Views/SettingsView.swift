import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        PageColumn(maxWidth: 680) {
            VStack(alignment: .leading, spacing: 48) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Settings").font(Typeface.serif(44)).tracking(-0.4)
                    Text("Everything stays on this Mac. No account, no analytics, no automatic cloud sync.")
                        .font(Typeface.serif(18)).lineSpacing(4).foregroundStyle(Color.ink2)
                }

                // Backup
                section("Backup", "An encrypted copy of your journal, saved to a folder or drive you choose. It protects you if this Mac is lost. You’ll need the backup password to restore.") {
                    row {
                        Text("Save backups to")
                        Spacer()
                        HStack(spacing: 10) {
                            Text(folderLabel).foregroundStyle(Color.ink2).lineLimit(1).truncationMode(.head)
                            Button("Change…") { app.chooseBackupFolder() }.buttonStyle(OutlineButtonStyle(height: 32))
                        }
                    }
                    rule
                    row {
                        Text("Back up automatically")
                        Spacer()
                        Picker("", selection: $app.backupFrequency) {
                            ForEach(BackupFrequency.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    rule
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Last backup")
                            Text(lastBackupLabel).font(Typeface.sans(12)).foregroundStyle(app.backupError == nil ? Color.inkSoft : Color.persimmonDeep)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            Button("Restore from backup…") { app.restoreFromBackup() }.buttonStyle(OutlineButtonStyle())
                            Button(app.backupRunning ? "Backing up…" : "Back up now") { app.backupNow() }
                                .buttonStyle(InkButtonStyle())
                                .disabled(app.backupRunning)
                        }
                    }
                    if BackupKeychain.exists {
                        rule
                        row {
                            Text("Backup password")
                            Spacer()
                            Button("Change password…") { app.passwordPrompt = .newBackupPassword }
                                .buttonStyle(OutlineButtonStyle(height: 32))
                        }
                    }
                }

                // App lock
                section("App lock", "For when someone else uses this Mac. Separate from backup: turning it on doesn’t change your backup password.") {
                    row {
                        Text("Ask for Touch ID or Mac password to open")
                        Spacer()
                        HibiToggle(isOn: $app.lockEnabled, label: "Ask for Touch ID or Mac password to open")
                    }
                    rule
                    row {
                        Text("Lock again after")
                        Spacer()
                        Picker("", selection: $app.lockAfter) {
                            Text("1 minute away").tag(1)
                            Text("5 minutes away").tag(5)
                            Text("15 minutes away").tag(15)
                            Text("Only when I quit").tag(-1)
                        }
                        .labelsHidden()
                        .fixedSize()
                        .disabled(!app.lockEnabled)
                    }
                }

                // Rituals
                section("Rituals", "Optional, one at a time. Each adds one small thing and nothing else.") {
                    ritual("Little seasons", "The year in seventy-two little seasons. Each day you write inks one stroke of the season’s drawing.", $app.ritualSeasons)
                    rule
                    ritual("Favorites", "Star an entry to find it again quickly.", $app.ritualFavorites)
                    rule
                    ritual("Prompts", "A gentle question on blank days, only when you ask for one.", $app.ritualPrompts)
                    rule
                    ritual("On this day", "Shows what you wrote on this date in earlier years.", $app.ritualOnThisDay)
                    rule
                    ritual("Monthly photo spread", "A quiet page of the month’s photos on the 1st.", $app.ritualPhotoSpread)
                }

                // Voice
                section("Voice", "Voice notes can be turned into text right here on this Mac with Whisper, which understands Turkish, English and many other languages. The model is downloaded once; your recordings never leave this Mac.") {
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Menu-bar capture")
                            Text("A microphone in the menu bar. Hold ⌥ Space anywhere to record to today.")
                                .font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.inkSoft)
                        }
                        Spacer()
                        HibiToggle(isOn: $app.menuBarCapture, label: "Menu-bar capture")
                    }
                    rule
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Transcribe voice notes")
                            Text("The text appears under each recording, and Search can find what you said.")
                                .font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.inkSoft)
                        }
                        Spacer()
                        HibiToggle(isOn: Binding(get: { app.transcriber.enabled }, set: { app.transcriber.enabled = $0 }),
                                   label: "Transcribe voice notes")
                    }
                    if app.transcriber.enabled {
                        rule
                        row {
                            Text("Model")
                            Spacer()
                            Picker("", selection: Binding(get: { app.transcriber.choice }, set: { app.transcriber.choice = $0 })) {
                                ForEach(Transcriber.ModelChoice.allCases) { Text($0.label).tag($0) }
                            }
                            .labelsHidden()
                            .fixedSize()
                            .disabled(isDownloading)
                        }
                        rule
                        row { transcriptionStatus }
                    }
                }

                // Search
                section("Search", "Search can also find days by what they’re about, not only by the words in them — in Turkish, English and many other languages. It uses EmbeddingGemma 2, a small model from Google that runs on this Mac. Nothing you write leaves this Mac.") {
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Search by meaning")
                            Text("“A walk with mum” also finds “Annemle sahilde yürüdük”.")
                                .font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.inkSoft)
                        }
                        Spacer()
                        HibiToggle(isOn: Binding(get: { app.meaning.enabled }, set: { app.meaning.enabled = $0 }),
                                   label: "Search by meaning")
                    }
                    if app.meaning.enabled {
                        rule
                        row { meaningStatus }
                    }
                }

                // About & updates
                section("About", "Hibi \(Updater.currentVersion). Your journal is kept in your Library folder, so updates never touch it.") {
                    row {
                        Text("Check for updates automatically")
                        Spacer()
                        HibiToggle(isOn: Binding(get: { app.updater.autoCheck }, set: { app.updater.autoCheck = $0 }),
                                   label: "Check for updates automatically")
                    }
                    rule
                    row {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(updateTitle)
                            if let sub = updateSubtitle {
                                Text(sub).font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.inkSoft)
                            }
                        }
                        Spacer()
                        updateButton
                    }
                    rule
                    row {
                        Text("Journal folder")
                        Spacer()
                        Button("Show in Finder") { NSWorkspace.shared.open(JournalStore.journalDir) }
                            .buttonStyle(OutlineButtonStyle(height: 32))
                    }
                }
            }
        }
    }

    // MARK: Transcription

    private var isDownloading: Bool {
        if case .downloading = app.transcriber.state { return true }
        return false
    }

    @ViewBuilder
    private var transcriptionStatus: some View {
        let t = app.transcriber
        switch t.state {
        case .downloading(let f):
            VStack(alignment: .leading, spacing: 8) {
                Text("Downloading the Whisper model… \(Int(f * 100))%")
                ProgressView(value: f).tint(Color.persimmon)
                Text("This happens once. You can keep writing meanwhile.")
                    .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
        case .preparing:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Preparing the model for this Mac…")
                    Text("The first time can take a minute or two.").font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
                }
            }
            Spacer()
        case .failed(let msg):
            VStack(alignment: .leading, spacing: 3) {
                Text("Transcription is paused")
                Text(msg).font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.persimmonDeep)
            }
            Spacer()
            Button("Try again") { t.start() }.buttonStyle(OutlineButtonStyle())
        case .needsDownload, .off:
            Text("The model will download when transcription starts.").foregroundStyle(Color.inkSoft)
            Spacer()
            Button("Download now") { t.start() }.buttonStyle(InkButtonStyle())
        case .ready:
            VStack(alignment: .leading, spacing: 3) {
                Text(t.active.isEmpty ? "Ready · runs on this Mac" : "Transcribing \(t.active.count) voice note\(t.active.count == 1 ? "" : "s")…")
                if let size = t.downloadedSize {
                    Text("Whisper model, \(size) on disk").font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
                }
            }
            Spacer()
            let backlog = t.backlogCount - t.active.count
            if backlog > 0 {
                Button("Transcribe \(backlog) earlier note\(backlog == 1 ? "" : "s")") { t.enqueueBacklog() }
                    .buttonStyle(OutlineButtonStyle())
            }
            Button("Remove model") { t.deleteModel() }
                .buttonStyle(OutlineButtonStyle())
                .disabled(!t.active.isEmpty)
        }
    }

    // MARK: Search by meaning

    @ViewBuilder
    private var meaningStatus: some View {
        let m = app.meaning
        switch m.state {
        case .downloading(let f):
            VStack(alignment: .leading, spacing: 8) {
                Text("Downloading the search model… \(Int(f * 100))%")
                ProgressView(value: f).tint(Color.persimmon)
                Text("310 MB, once. You can keep writing meanwhile.")
                    .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
        case .preparing:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Getting ready…")
            }
            Spacer()
        case .indexing(let done, let total):
            VStack(alignment: .leading, spacing: 8) {
                Text("Reading your journal… \(done) of \(total) days")
                ProgressView(value: Double(done), total: Double(max(1, total))).tint(Color.persimmon)
                Text("This happens once; after that only new writing is read.")
                    .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
        case .failed(let msg):
            VStack(alignment: .leading, spacing: 3) {
                Text("Search by meaning is paused")
                Text(msg).font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.persimmonDeep)
            }
            Spacer()
            Button("Try again") { m.start() }.buttonStyle(OutlineButtonStyle())
        case .needsDownload, .off:
            Text("The model (310 MB) downloads once.").foregroundStyle(Color.inkSoft)
            Spacer()
            Button("Download now") { m.start() }.buttonStyle(InkButtonStyle())
        case .ready:
            VStack(alignment: .leading, spacing: 3) {
                Text("Ready · \(m.indexedDays) day\(m.indexedDays == 1 ? "" : "s") indexed")
                Text("EmbeddingGemma 2 by Google (Apache 2.0) · runs on this Mac")
                    .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
            Spacer()
            Button("Remove model") { m.deleteModel() }.buttonStyle(OutlineButtonStyle())
        }
    }

    // MARK: Pieces

    private var folderLabel: String {
        guard let url = app.backupFolder else { return "Not chosen yet" }
        let parts = url.pathComponents
        if parts.count >= 3, parts[1] == "Volumes" {
            return ([parts[2]] + parts.dropFirst(3).suffix(1)).joined(separator: " › ")
        }
        return parts.suffix(2).joined(separator: " › ")
    }

    private var lastBackupLabel: String {
        if let e = app.backupError { return e }
        guard let d = app.lastBackup else { return "Never" }
        return "\(Fmt.backupStamp(d)) · encrypted"
    }

    private var updateTitle: String {
        switch app.updater.state {
        case .checking: return "Checking for updates…"
        case .available: return "Hibi \(app.updater.release?.version ?? "") is available"
        case .downloading: return "Downloading the update…"
        case .installing: return "Installing — Hibi will reopen"
        case .upToDate: return "Hibi is up to date"
        case .failed: return "Updates"
        case .idle: return "Updates"
        }
    }

    private var updateSubtitle: String? {
        switch app.updater.state {
        case .failed(let msg): return msg
        case .available:
            let notes = app.updater.release?.notes.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return notes.isEmpty ? "Your journal stays exactly where it is." : String(notes.prefix(240))
        default:
            if let d = app.updater.lastChecked { return "Last checked \(Fmt.time.string(from: d))" }
            return nil
        }
    }

    @ViewBuilder
    private var updateButton: some View {
        switch app.updater.state {
        case .available:
            Button("Update and reopen") { Task { await app.updater.install { app.store.flush() } } }
                .buttonStyle(InkButtonStyle())
        case .checking, .downloading, .installing:
            ProgressView().controlSize(.small)
        default:
            Button("Check now") { Task { await app.updater.check() } }.buttonStyle(OutlineButtonStyle())
        }
    }

    private func section<C: View>(_ title: String, _ blurb: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionRule(title: title)
            Text(blurb).font(Typeface.sans(14)).lineSpacing(4).foregroundStyle(Color.ink2).frame(maxWidth: 560, alignment: .leading)
            card(content)
        }
    }

    private func card<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 0) { content() }
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.paper))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.hairline))
    }

    private func row<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 12) { content() }
            .font(Typeface.sans(14))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
    }

    private var rule: some View { Rectangle().fill(Color.rowRule).frame(height: 1) }

    private func ritual(_ name: String, _ desc: String, _ on: Binding<Bool>) -> some View {
        row {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                Text(desc).font(Typeface.sans(12)).lineSpacing(2).foregroundStyle(Color.inkSoft)
            }
            Spacer(minLength: 16)
            HibiToggle(isOn: on, label: name)
        }
    }
}

// MARK: - Password sheet

struct PasswordSheet: View {
    @Environment(AppModel.self) private var app
    let prompt: PasswordPrompt
    @State private var pw = ""
    @State private var confirm = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch prompt {
            case .newBackupPassword:
                Text("Choose a backup password").font(Typeface.serif(26))
                Text("Backups are encrypted with this password. You’ll need it to restore — it can’t be recovered, so keep it somewhere safe. Hibi remembers it in your keychain for automatic backups.")
                    .font(Typeface.sans(13)).lineSpacing(3).foregroundStyle(Color.ink2)
                SecureField("Password", text: $pw).focused($focused)
                SecureField("Type it again", text: $confirm)
                if !confirm.isEmpty && pw != confirm {
                    Text("The passwords don’t match yet.").font(Typeface.sans(12)).foregroundStyle(Color.persimmonDeep)
                }
            case .restore(let url):
                Text("Restore from backup").font(Typeface.serif(26))
                Text("“\(url.lastPathComponent)” will replace the journal on this Mac. Your current journal is kept in a separate folder, just in case.")
                    .font(Typeface.sans(13)).lineSpacing(3).foregroundStyle(Color.ink2)
                SecureField("Backup password", text: $pw).focused($focused)
            }
            HStack {
                Spacer()
                Button("Cancel") { app.passwordPrompt = nil }.buttonStyle(OutlineButtonStyle()).keyboardShortcut(.cancelAction)
                Button(primaryLabel) { submit() }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(!valid)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(28)
        .frame(width: 440)
        .background(Color.ivory)
        .onAppear { focused = true }
    }

    private var primaryLabel: String {
        if case .restore = prompt { return "Restore" }
        return "Save and back up"
    }

    private var valid: Bool {
        if case .newBackupPassword = prompt { return pw.count >= 6 && pw == confirm }
        return !pw.isEmpty
    }

    private func submit() {
        guard valid else { return }
        let p = prompt
        app.passwordPrompt = nil
        switch p {
        case .newBackupPassword: app.setBackupPassword(pw)
        case .restore(let url): app.restore(url, password: pw)
        }
    }
}
