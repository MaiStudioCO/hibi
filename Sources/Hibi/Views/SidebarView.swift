import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var app

    private enum Item { case today, journal, search, settings, none }

    private var active: Item {
        switch app.route {
        case .today: return .today
        case .day(let k): return k == app.todayKey ? .today : .journal
        case .journal, .season: return .journal
        case .search: return .search
        case .settings: return .settings
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Hibi").font(Typeface.serif(25, weight: .medium)).tracking(-0.25)
                Text("日々").font(Typeface.mincho(13)).foregroundStyle(Color.persimmon)
            }
            .padding(.horizontal, 12)
            .padding(.top, 22) // clears the window buttons

            VStack(spacing: 2) {
                row(.today, icon: "sun.horizon", title: "Today",
                    trailing: Fmt.dayNum.string(from: DayKey.date(from: app.todayKey) ?? Date())) { app.openToday() }
                row(.journal, icon: "book.closed", title: "Journal") { app.go(.journal) }
                row(.search, icon: "magnifyingglass", title: "Search", trailing: "⌘F") { app.openSearch() }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 14) {
                if app.updater.state == .available, let r = app.updater.release {
                    Button {
                        app.go(.settings)
                    } label: {
                        HStack(spacing: 8) {
                            Circle().fill(Color.persimmon).frame(width: 6, height: 6)
                            Text("Hibi \(r.version) is ready")
                                .font(Typeface.sans(12, weight: .medium))
                                .foregroundStyle(Color.persimmonDeep)
                        }
                    }
                    .buttonStyle(.plain)
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: app.backupRunning ? "arrow.triangle.2.circlepath" : "internaldrive")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSoft)
                        .padding(.top, 2)
                    Text("Kept on this Mac\n\(backupLine)")
                        .font(Typeface.sans(12))
                        .lineSpacing(3)
                        .foregroundStyle(Color.inkSoft)
                }

                HStack(spacing: 4) {
                    Button { app.go(.settings) } label: {
                        Image(systemName: "gearshape").font(.system(size: 16))
                    }
                    .buttonStyle(GhostIconButtonStyle(active: active == .settings))
                    .help("Settings")
                    .accessibilityLabel("Settings")

                    if app.lockEnabled {
                        Button { app.lockNow() } label: {
                            Image(systemName: "lock").font(.system(size: 16))
                        }
                        .buttonStyle(GhostIconButtonStyle())
                        .help("Lock journal (⌘L)")
                        .accessibilityLabel("Lock journal")
                    }
                }
                .padding(.leading, -12)
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 28)
        .padding(.horizontal, 14)
        .padding(.bottom, 20)
        .frame(width: 232)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color.washi)
        .overlay(alignment: .trailing) { Rectangle().fill(Color.hairline).frame(width: 1) }
    }

    private var backupLine: String {
        if app.backupRunning { return "Backing up…" }
        if let last = app.lastBackup { return "Backed up \(Fmt.relativeDay(last))" }
        return "Not backed up yet"
    }

    private func row(_ item: Item, icon: String, title: String, trailing: String? = nil, action: @escaping () -> Void) -> some View {
        let on = active == item
        return Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 15)).frame(width: 18)
                Text(title).font(Typeface.sans(14, weight: .medium))
                Spacer()
                if let trailing {
                    Text(trailing).font(Typeface.sans(12)).monospacedDigit().foregroundStyle(Color.meta)
                }
            }
            .foregroundStyle(on ? Color.ink : Color.ink2)
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(on ? Color.paper : Color.clear)
                    .shadow(color: on ? Color.ink.opacity(0.08) : .clear, radius: 1, y: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
