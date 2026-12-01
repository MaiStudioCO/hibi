import SwiftUI

struct JournalView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        PageColumn(maxWidth: app.journalTab == .seasons ? 960 : 760) {
            HStack(alignment: .bottom) {
                Text("Journal").font(Typeface.serif(44)).tracking(-0.4)
                Spacer()
                Segmented(options: tabs, selection: $app.journalTab)
            }
            .padding(.bottom, app.journalTab == .list ? 40 : 36)

            switch app.journalTab {
            case .list: JournalListView()
            case .calendar: CalendarView()
            case .seasons: SeasonsYearView()
            case .photos: PhotosGridView()
            }
        }
    }

    private var tabs: [(JournalTab, String)] {
        var t: [(JournalTab, String)] = [(.list, "List"), (.calendar, "Calendar")]
        if app.ritualSeasons { t.append((.seasons, "Seasons")) }
        t.append((.photos, "Photos"))
        return t
    }
}

// MARK: - List

struct JournalListView: View {
    @Environment(AppModel.self) private var app
    @State private var favoritesOnly = false

    var body: some View {
        let entries = app.store.writtenEntries.filter { !favoritesOnly || $0.favorite }
        let months = Dictionary(grouping: entries) { String($0.id.prefix(7)) }
        let keys = months.keys.sorted(by: >)

        if app.ritualFavorites && app.store.writtenEntries.contains(where: \.favorite) {
            HStack {
                Spacer()
                Button {
                    favoritesOnly.toggle()
                } label: {
                    Label("Favorites", systemImage: favoritesOnly ? "star.fill" : "star")
                }
                .buttonStyle(ChipStyle(selected: favoritesOnly))
            }
            .padding(.bottom, 16)
        }

        if entries.isEmpty {
            EmptyJournal(text: favoritesOnly ? "No favorites yet. Star a day to find it here." : "Your days will gather here.")
        }

        VStack(alignment: .leading, spacing: 36) {
            ForEach(keys, id: \.self) { m in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 14) {
                        Text(Fmt.monthYear.string(from: DayKey.date(from: m + "-01") ?? Date())).trackedCaps()
                        Rectangle().fill(Color.hairline).frame(height: 1)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(months[m] ?? []) { e in
                            EntryRow(entry: e)
                                .overlay(alignment: .bottom) { HairlineDivider() }
                        }
                    }
                }
            }
        }
    }
}

struct EntryRow: View {
    @Environment(AppModel.self) private var app
    let entry: Entry

    var body: some View {
        Button { app.go(.day(entry.id)) } label: {
            HStack(alignment: .center, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Fmt.dayNum.string(from: entry.date)).font(Typeface.mincho(36))
                    Text(Fmt.weekdayShort.string(from: entry.date)).trackedCaps(11, color: .inkSoft, tracking: 0.14)
                }
                .frame(width: 64, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    if !entry.title.isEmpty {
                        HStack(spacing: 8) {
                            Text(entry.title).font(Typeface.serif(21, weight: .medium))
                            if entry.favorite && app.ritualFavorites {
                                Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(Color.persimmon)
                            }
                        }
                    }
                    if !entry.excerpt.isEmpty {
                        Text(entry.excerpt)
                            .font(Typeface.serif(17))
                            .lineSpacing(3)
                            .foregroundStyle(Color.ink2)
                            .lineLimit(2)
                    }
                    meta
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    if let p = entry.photos.first, let f = p.file {
                        ThumbView(url: app.store.mediaURL(f, in: entry.id), maxPixel: 200)
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                .frame(width: 84, alignment: .trailing)
            }
            .foregroundStyle(Color.ink)
            .padding(.vertical, 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var meta: some View {
        HStack(spacing: 14) {
            let photos = entry.photos.count
            if photos > 0 { Label(photos == 1 ? "Photo" : "\(photos) photos", systemImage: "photo") }
            if let v = entry.voices.first {
                Label(entry.voices.count > 1 ? "\(entry.voices.count) voice notes" : v.duration.clock, systemImage: "waveform")
            }
            if entry.hasSketch { Label("Sketch", systemImage: "scribble") }
            if entry.hasNote { Label("Note", systemImage: "note.text") }
        }
        .labelStyle(SmallLabel())
        .font(Typeface.sans(12))
        .foregroundStyle(Color.inkSoft)
        .padding(.top, 2)
    }
}

struct SmallLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 11))
            configuration.title
        }
    }
}

struct EmptyJournal: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Typeface.serif(18, italic: true))
            .foregroundStyle(Color.inkSoft)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 60)
    }
}

// MARK: - Calendar

struct CalendarView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        let cal = DayKey.calendar
        let month = cal.date(from: cal.dateComponents([.year, .month], from: app.calendarMonth))!
        let range = cal.range(of: .day, in: .month, for: month)!
        let firstWeekday = (cal.component(.weekday, from: month) + 5) % 7 // Monday = 0
        let cells: [Date?] = Array(repeating: nil, count: firstWeekday)
            + range.map { cal.date(byAdding: .day, value: $0 - 1, to: month)! }
        let padded = cells + Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        let prev = cal.date(byAdding: .month, value: -1, to: month)!
        let next = cal.date(byAdding: .month, value: 1, to: month)!

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { app.calendarMonth = prev } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(MonthNavStyle())
                    .accessibilityLabel(Fmt.monthYear.string(from: prev))
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(Fmt.month.string(from: month)).font(Typeface.serif(28, italic: true))
                    Text(Fmt.year.string(from: month)).font(Typeface.sans(12, weight: .semibold)).tracking(2.2).foregroundStyle(Color.persimmon)
                }
                Spacer()
                Button { app.calendarMonth = next } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(MonthNavStyle())
                    .accessibilityLabel(Fmt.monthYear.string(from: next))
            }
            .padding(.bottom, 20)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], id: \.self) { d in
                    Text(d).trackedCaps(11, color: .inkSoft, tracking: 0.14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 8)
                        .padding(.bottom, 2)
                }
                ForEach(Array(padded.enumerated()), id: \.offset) { _, d in
                    if let d { cell(d) } else { Color.clear.frame(height: 92) }
                }
            }

            HStack(spacing: 24) {
                legend("Day with photos") { RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xC7A070)).frame(width: 14, height: 14) }
                legend("Words, voice or sketches") { Circle().fill(Color.persimmon).frame(width: 6, height: 6) }
                legend("Today") { RoundedRectangle(cornerRadius: 2).strokeBorder(Color.persimmon, lineWidth: 2).frame(width: 12, height: 12) }
            }
            .font(Typeface.sans(12))
            .foregroundStyle(Color.inkSoft)
            .padding(.top, 22)
        }
    }

    private func legend<V: View>(_ text: String, @ViewBuilder _ mark: () -> V) -> some View {
        HStack(spacing: 8) { mark(); Text(text) }
    }

    private func cell(_ d: Date) -> some View {
        let key = DayKey.key(for: d)
        let e = app.store.entry(key)
        let has = e.hasContent
        let photo = e.photos.first?.file.map { app.store.mediaURL($0, in: key) }
        let isToday = key == app.todayKey
        let future = key > app.todayKey
        return Button {
            app.go(.day(key))
        } label: {
            ZStack(alignment: .topLeading) {
                if let photo {
                    ThumbView(url: photo, maxPixel: 240)
                } else {
                    Rectangle().fill(has ? Color.paper : Color.clear)
                }
                VStack(alignment: .leading) {
                    Text(Fmt.dayNum.string(from: d))
                        .font(Typeface.mincho(17))
                        .foregroundStyle(has ? Color.ink : (future ? Color.dim : Color.meta))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 3).fill(photo != nil ? Color.paper : .clear))
                    Spacer()
                    if has && (e.hasWriting || !e.voices.isEmpty || e.hasSketch || e.hasNote) && photo == nil {
                        Circle().fill(Color.persimmon).frame(width: 6, height: 6).padding(.leading, 6).padding(.bottom, 2)
                    }
                }
                .padding(8)
            }
            .frame(height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(isToday ? Color.persimmon : (photo != nil ? .clear : Color.hairline), lineWidth: isToday ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(future)
        .accessibilityLabel("\(Fmt.longDay.string(from: d))" + (photo != nil ? ", has photos" : has ? ", has an entry" : ", no entry"))
    }
}

struct MonthNavStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: 44, height: 44)
            .background(Circle().fill(configuration.isPressed ? Color.menuHover : .clear))
            .overlay(Circle().strokeBorder(Color.hairline))
            .contentShape(Circle())
    }
}

// MARK: - Photos

struct PhotosGridView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let items: [(key: String, block: Block)] = app.store.writtenEntries.flatMap { e in e.photos.map { (e.id, $0) } }
        let months = Dictionary(grouping: items) { String($0.key.prefix(7)) }
        let keys = months.keys.sorted(by: >)
        if items.isEmpty {
            EmptyJournal(text: "Photos you add to your days will gather here.")
        }
        VStack(alignment: .leading, spacing: 36) {
            ForEach(keys, id: \.self) { m in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        Text(Fmt.monthYear.string(from: DayKey.date(from: m + "-01") ?? Date())).trackedCaps()
                        Rectangle().fill(Color.hairline).frame(height: 1)
                    }
                    .id("photos-" + m)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                        ForEach(months[m] ?? [], id: \.block.id) { item in
                            Button { app.go(.day(item.key)) } label: {
                                ThumbView(url: app.store.mediaURL(item.block.file!, in: item.key), maxPixel: 400)
                                    .aspectRatio(1, contentMode: .fill)
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                                    .overlay(alignment: .bottomLeading) {
                                        Text(Fmt.dayNum.string(from: DayKey.date(from: item.key) ?? Date()))
                                            .font(Typeface.mincho(14))
                                            .padding(.horizontal, 6).padding(.vertical, 3)
                                            .background(RoundedRectangle(cornerRadius: 3).fill(Color.paper.opacity(0.92)))
                                            .padding(6)
                                    }
                            }
                            .buttonStyle(.plain)
                            .help(item.block.caption)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Rituals shown on Today

struct OnThisDay: View {
    @Environment(AppModel.self) private var app
    let dayKey: String
    var body: some View {
        let md = dayKey.suffix(5)
        let past = app.store.writtenEntries.filter { $0.id.hasSuffix(md) && $0.id < dayKey }
        if !past.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionRule(title: "On this day")
                ForEach(past) { e in
                    Button { app.go(.day(e.id)) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text(Fmt.year.string(from: e.date)).font(Typeface.mincho(20)).frame(width: 56, alignment: .leading)
                            Text(e.title.isEmpty ? e.excerpt : e.title)
                                .font(Typeface.serif(17)).foregroundStyle(Color.ink2).lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct MonthPhotoSpread: View {
    @Environment(AppModel.self) private var app
    let dayKey: String
    var body: some View {
        let lastMonth = DayKey.calendar.date(byAdding: .month, value: -1, to: DayKey.date(from: dayKey) ?? Date())!
        let prefix = String(DayKey.key(for: lastMonth).prefix(7))
        let items = app.store.writtenEntries.filter { $0.id.hasPrefix(prefix) }.flatMap { e in e.photos.map { (e.id, $0) } }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionRule(title: "\(Fmt.month.string(from: lastMonth)) in photos")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(Array(items.prefix(12).enumerated()), id: \.offset) { _, item in
                        Button { app.go(.day(item.0)) } label: {
                            ThumbView(url: app.store.mediaURL(item.1.file!, in: item.0), maxPixel: 300)
                                .aspectRatio(1, contentMode: .fill)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
