import SwiftUI

/// The journal's cloth spine: a narrow linen-bound strip with 日々 stamped in gilt,
/// small stamped places to go, and a persimmon ribbon that lies across today's page.
struct SidebarView: View {
    @Environment(AppModel.self) private var app

    static let width: CGFloat = 78

    private enum Item { case today, journal, seasons, search, settings }

    private var active: Item? {
        switch app.route {
        case .today: return .today
        case .day(let k): return k == app.todayKey ? .today : .journal
        case .journal: return app.journalTab == .seasons && app.ritualSeasons ? .seasons : .journal
        case .season: return app.ritualSeasons ? .seasons : .journal
        case .search: return .search
        case .settings: return .settings
        }
    }

    private var onToday: Bool { active == .today }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 50) // the window buttons sit here

            SpineBand()
            VerticalText(text: "日々", size: 21, spacing: 0.5, color: .gilt)
                .shadow(color: .black.opacity(0.45), radius: 0, x: 0, y: -0.6) // pressed into the cloth
                .padding(.vertical, 14)
                .accessibilityLabel("Hibi")
            SpineBand()

            VStack(spacing: 6) {
                place(.today, icon: "sun.horizon", label: "Today", help: "Today (⌘0)") { app.openToday() }
                place(.journal, icon: "book.closed", label: "Journal", help: "Journal (⌘1)") {
                    if app.journalTab == .seasons { app.journalTab = .list }
                    app.go(.journal)
                }
                if app.ritualSeasons {
                    place(.seasons, icon: "leaf", label: "Seasons", help: "The 72 little seasons") {
                        app.journalTab = .seasons
                        app.go(.journal)
                    }
                }
                place(.search, icon: "magnifyingglass", label: "Search", help: "Search (⌘F)") { app.openSearch() }
            }
            .padding(.top, 22)

            Spacer(minLength: 16)

            if app.ritualSeasons {
                let now = Seasons.current()
                Button {
                    app.go(.season(number: now.season.number, year: now.year))
                } label: {
                    VerticalText(text: now.season.japanese, size: 12, spacing: 0.3, color: .gilt.opacity(0.62))
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Gloss.text(for: now.season.japanese) ?? now.season.english)
                .accessibilityLabel("This little season: \(now.season.english)")
                .padding(.bottom, 14)
            }

            SpineBand()

            VStack(spacing: 2) {
                Image(systemName: app.backupRunning ? "arrow.triangle.2.circlepath" : "internaldrive")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.spineInk.opacity(0.8))
                    .frame(width: 44, height: 34)
                    .help("Kept on this Mac · \(backupLine)")
                    .accessibilityLabel("Kept on this Mac. \(backupLine)")

                if app.lockEnabled {
                    Button { app.lockNow() } label: {
                        Image(systemName: "lock").font(.system(size: 14))
                    }
                    .buttonStyle(SpineIconStyle())
                    .help("Lock journal (⌘L)")
                    .accessibilityLabel("Lock journal")
                }

                Button { app.go(.settings) } label: {
                    Image(systemName: "gearshape").font(.system(size: 15))
                        .overlay(alignment: .topTrailing) {
                            if updateReady {
                                Circle().fill(Color.persimmon)
                                    .overlay(Circle().stroke(Color.spine, lineWidth: 1.5))
                                    .frame(width: 8, height: 8)
                                    .offset(x: 4, y: -3)
                            }
                        }
                }
                .buttonStyle(SpineIconStyle(active: active == .settings))
                .help(updateReady ? "Hibi \(app.updater.release?.version ?? "") is ready — open Settings" : "Settings (⌘,)")
                .accessibilityLabel(updateReady ? "Settings, update ready" : "Settings")
            }
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(SpineCloth())
        .overlay(alignment: .trailing) {
            // The hinge: a soft highlight where the cloth turns, then the page's gutter shadow.
            HStack(spacing: 0) {
                Rectangle().fill(Color.white.opacity(0.07)).frame(width: 1)
                Rectangle().fill(Color.black.opacity(0.35)).frame(width: 1)
                LinearGradient(colors: [Color.black.opacity(0.13), Color.black.opacity(0.04), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 22)
                    .allowsHitTesting(false)
            }
            .offset(x: 22)
        }
        .overlay(alignment: .topTrailing) {
            Ribbon(long: onToday)
                .offset(x: 17) // lies on the page, just past the gutter
                .onTapGesture { app.openToday() }
                .help("Today’s page")
                .accessibilityElement()
                .accessibilityLabel("Ribbon: go to today")
                .accessibilityAddTraits(.isButton)
        }
        .zIndex(1)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: onToday)
    }

    private var updateReady: Bool { app.updater.state == .available && app.updater.release != nil }

    private var backupLine: String {
        if app.backupRunning { return "Backing up…" }
        if let last = app.lastBackup { return "Backed up \(Fmt.relativeDay(last))" }
        return "Not backed up yet"
    }

    private func place(_ item: Item, icon: String, label: String, help: String,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 17))
                Text(label.uppercased())
                    .font(Typeface.sans(8.5, weight: .semibold))
                    .tracking(0.9)
            }
        }
        .buttonStyle(SpinePlaceStyle(active: active == item))
        .help(help)
        .accessibilityLabel(label)
        .accessibilityAddTraits(active == item ? .isSelected : [])
    }
}

// MARK: - Pieces

extension Color {
    static let spine = Color(hex: 0x2D3747)      // indigo book cloth
    static let spineDeep = Color(hex: 0x232B38)
    static let spineInk = Color(hex: 0x9CA6B5)   // stamped, unlit
    static let spineLit = Color(hex: 0xF3EBDB)   // stamped, lit
    static let gilt = Color(hex: 0xD6B97A)       // gold foil
}

/// Linen weave: fine crossing threads over the cloth colour, slightly darker towards the edges.
private struct SpineCloth: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [.spineDeep, .spine, .spine, .spineDeep],
                           startPoint: .leading, endPoint: .trailing)
            Canvas { ctx, size in
                var seed: UInt64 = 0x9E3779B97F4A7C15
                func next() -> Double {
                    seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                    return Double(seed % 1000) / 1000
                }
                var y: CGFloat = 0
                while y < size.height {
                    let a = 0.025 + next() * 0.04
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.6)),
                             with: .color(.white.opacity(a)))
                    y += 1.6
                }
                var x: CGFloat = 0
                while x < size.width {
                    let a = 0.04 + next() * 0.05
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: size.height)),
                             with: .color(.black.opacity(a)))
                    x += 1.7
                }
            }
            .drawingGroup()
        }
        .accessibilityHidden(true)
    }
}

/// Two gilt rules, like the raised bands on a bound spine.
private struct SpineBand: View {
    var body: some View {
        VStack(spacing: 3) {
            Rectangle().fill(Color.gilt.opacity(0.55)).frame(height: 0.75)
            Rectangle().fill(Color.gilt.opacity(0.3)).frame(height: 0.75)
        }
        .padding(.horizontal, 14)
        .accessibilityHidden(true)
    }
}

/// The persimmon page-marker ribbon with a swallowtail end.
private struct Ribbon: View {
    var long: Bool
    var body: some View {
        RibbonShape()
            .fill(LinearGradient(colors: [Color(hex: 0x9E3B27), .persimmon, Color(hex: 0xA94330)],
                                 startPoint: .leading, endPoint: .trailing))
            .overlay(
                RibbonShape().stroke(Color.black.opacity(0.12), lineWidth: 0.5)
            )
            .frame(width: 13, height: long ? 236 : 128)
            .shadow(color: .black.opacity(0.18), radius: 1.5, x: 1, y: 1)
            .contentShape(RibbonShape())
    }
}

private struct RibbonShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.width * 0.75))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// A place on the spine: icon and tiny stamped caps; lit when you're there.
private struct SpinePlaceStyle: ButtonStyle {
    var active: Bool
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(active ? Color.spineLit : (hover ? Color.spineLit.opacity(0.85) : Color.spineInk))
            .frame(width: Self.width, height: 54)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.white.opacity(active ? 0.07 : (configuration.isPressed ? 0.05 : 0)))
            )
            .overlay(alignment: .leading) {
                if active {
                    Capsule().fill(Color.gilt).frame(width: 2, height: 22).offset(x: -6)
                }
            }
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
    static let width: CGFloat = 60
}

private struct SpineIconStyle: ButtonStyle {
    var active = false
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(active || hover ? Color.spineLit : Color.spineInk)
            .frame(width: 44, height: 36)
            .background(RoundedRectangle(cornerRadius: 7)
                .fill(Color.white.opacity(active ? 0.07 : (configuration.isPressed ? 0.05 : 0))))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}
