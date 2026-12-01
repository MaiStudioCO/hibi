import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension JournalStore {
    func writtenCount(_ season: LittleSeason, year: Int) -> Int {
        Seasons.days(of: season, year: year).filter { isWritten($0) }.count
    }
}

/// The little-season line under the date on a day's page.
struct SeasonStrip: View {
    @Environment(AppModel.self) private var app
    let dayKey: String

    var body: some View {
        let date = DayKey.date(from: dayKey) ?? Date()
        let (season, year) = Seasons.current(for: date)
        let days = Seasons.days(of: season, year: year)
        let written = min(5, days.filter { app.store.isWritten($0) }.count)
        Button {
            app.go(.season(number: season.number, year: year))
        } label: {
            HStack(spacing: 18) {
                MotifView(kind: season.motif, inked: written, size: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Little season \(season.number) of 72").trackedCaps(11, tracking: 0.16)
                    Text(season.english).font(Typeface.serif(21, italic: true)).foregroundStyle(Color.ink)
                    HStack(spacing: 0) {
                        Text(season.japanese).font(Typeface.mincho(12))
                            .help(Gloss.text(for: season.japanese) ?? season.english)
                        Text(" · \(Seasons.rangeLabel(season, year: year))\(tail(days))")
                            .font(Typeface.sans(12))
                    }
                    .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 12)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(days, id: \.self) { k in dayDot(k) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(dotsLabel(days))
            }
            .padding(.top, 18)
            .padding(.bottom, 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { HairlineDivider() }
    }

    private func tail(_ days: [String]) -> String {
        guard days.contains(app.todayKey), let i = days.firstIndex(of: app.todayKey) else { return "" }
        let left = days.count - 1 - i
        switch left {
        case 0: return " · ends today"
        case 1: return " · ends tomorrow"
        default: return " · \(left) days left"
        }
    }

    private func dayDot(_ k: String) -> some View {
        let written = app.store.isWritten(k)
        let isToday = k == app.todayKey
        let future = k > app.todayKey
        let n = Fmt.dayNum.string(from: DayKey.date(from: k) ?? Date())
        return VStack(spacing: 5) {
            ZStack {
                if written {
                    Circle().fill(Color.ink)
                } else if isToday {
                    Circle().strokeBorder(Color.persimmon, lineWidth: 2)
                } else if future {
                    Circle().strokeBorder(Color(hex: 0xCFC4B0), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                } else {
                    Circle().strokeBorder(Color.toggleOff, lineWidth: 1.5)
                }
            }
            .frame(width: 12, height: 12)
            Text(n)
                .font(Typeface.sans(11))
                .monospacedDigit()
                .foregroundStyle(isToday ? Color.persimmonDeep : Color.inkSoft)
        }
    }

    private func dotsLabel(_ days: [String]) -> String {
        let w = days.filter { app.store.isWritten($0) }.compactMap { DayKey.date(from: $0) }.map { Fmt.dayNum.string(from: $0) }
        return w.isEmpty ? "No days written yet this season" : "Written on " + w.joined(separator: ", ")
    }
}

// MARK: - The year in 72 little seasons

struct SeasonsYearView: View {
    @Environment(AppModel.self) private var app
    @State private var year: Int = Seasons.current().year

    var body: some View {
        let (current, currentYear) = Seasons.current(for: DayKey.date(from: app.todayKey) ?? Date())
        let isThisYear = year == currentYear
        let counts: [Int] = Seasons.all.map { s in
            if isThisYear && s.number > current.number { return -1 }
            if year > currentYear { return -1 }
            return min(5, app.store.writtenCount(s, year: year))
        }
        let passed = isThisYear ? current.number - 1 : (year < currentYear ? 72 : 0)
        let full = counts.filter { $0 >= 5 }.count
        let daysWritten = Seasons.all.reduce(0) { $0 + app.store.writtenCount($1, year: year) }

        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(String(year)).font(Typeface.mincho(40))
                        Text("in seventy-two little seasons").font(Typeface.serif(20, italic: true))
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Button { year -= 1 } label: { Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold)) }
                            .buttonStyle(.plain).frame(width: 28, height: 28).accessibilityLabel("Previous year")
                        Button { year += 1 } label: { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)) }
                            .buttonStyle(.plain).frame(width: 28, height: 28).disabled(year >= currentYear)
                            .accessibilityLabel("Next year")
                    }
                    .foregroundStyle(Color.ink2)
                }
                Text("\(passed) seasons so far · \(full) drawn in full · \(daysWritten) days written")
                    .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)

                // One bar per little season, darker where more days were written.
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<72, id: \.self) { i in
                        let n = counts[i]
                        let isNow = isThisYear && i + 1 == current.number
                        Button {
                            app.go(.season(number: i + 1, year: year))
                        } label: {
                            Group {
                                if n < 0 {
                                    RoundedRectangle(cornerRadius: 2)
                                        .strokeBorder(Color(hex: 0xCFC4B0), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                                        .frame(height: 8)
                                } else {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(isNow ? Color.ink : Self.tone[n])
                                        .overlay(isNow ? RoundedRectangle(cornerRadius: 2).strokeBorder(Color.persimmon, lineWidth: 2) : nil)
                                        .frame(height: 10 + CGFloat(n) * 4.8)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("\(Seasons.all[i].number). \(Seasons.all[i].english)")
                    }
                }
                .frame(height: 34, alignment: .bottom)
                .accessibilityLabel("Overview of the year: one bar per little season, darker where more days were written")

                HStack(spacing: 3) {
                    quarter("Spring · 4 Feb", on: isThisYear && current.number <= 18)
                    quarter("Summer · 5 May", on: isThisYear && (19...36).contains(current.number))
                    quarter("Autumn · 7 Aug", on: isThisYear && (37...54).contains(current.number))
                    quarter("Winter · 7 Nov", on: isThisYear && current.number >= 55)
                }
            }
            .padding(.bottom, 44)

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(Seasons.all) { s in
                            column(s, inked: counts[s.number - 1], isNow: isThisYear && s.number == current.number)
                                .id(s.number)
                        }
                    }
                }
                .overlay(alignment: .top) { HairlineDivider() }
                .overlay(alignment: .bottom) { HairlineDivider() }
                .onAppear {
                    let target = isThisYear ? max(1, current.number - 6) : 1
                    proxy.scrollTo(target, anchor: .leading)
                }
                .onChange(of: year) { _, _ in proxy.scrollTo(1, anchor: .leading) }
            }

            Text("Each little season lasts about five days. Every day you write inks one stroke of its drawing; write all five and it takes on its colour. Missed days simply stay pale.")
                .font(Typeface.serif(17))
                .lineSpacing(5)
                .foregroundStyle(Color.ink2)
                .frame(maxWidth: 620, alignment: .leading)
                .padding(.top, 22)
        }
    }

    static let tone: [Color] = [Color(hex: 0xE2D9C8), Color(hex: 0xCBBFAB), Color(hex: 0xA99D89), Color(hex: 0x7E7465), Color(hex: 0x4E4840), Color.persimmon]

    private func quarter(_ label: String, on: Bool) -> some View {
        Text(label)
            .trackedCaps(11, color: on ? .persimmonDeep : .inkSoft, tracking: 0.14)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(on ? Color.persimmon : Color.border).frame(height: 1) }
    }

    private func column(_ s: LittleSeason, inked: Int, isNow: Bool) -> some View {
        let future = inked < 0
        return Button {
            app.go(.season(number: s.number, year: year))
        } label: {
            VStack(spacing: 14) {
                Text("\(s.number)").font(Typeface.sans(11)).monospacedDigit().foregroundStyle(Color.inkSoft)
                VerticalText(text: s.japanese, size: 16, spacing: 0.2,
                             color: isNow ? .persimmon : (future ? .dim : .ink2))
                    .frame(height: 84, alignment: .top)
                MotifView(kind: s.motif, inked: inked, size: 72)
                Text(s.english)
                    .font(Typeface.serif(14))
                    .multilineTextAlignment(.center)
                    .lineSpacing(1)
                    .frame(minHeight: 54, alignment: .top)
                Text(Seasons.rangeLabel(s, year: year)).font(Typeface.sans(11)).foregroundStyle(Color.inkSoft)
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { j in
                        Group {
                            if future {
                                Circle().strokeBorder(Color(hex: 0xCFC4B0), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            } else if j < inked {
                                Circle().fill(Color.ink)
                            } else {
                                Circle().strokeBorder(Color.toggleOff, lineWidth: 1.5)
                            }
                        }
                        .frame(width: 8, height: 8)
                    }
                }
            }
            .foregroundStyle(future ? Color.meta : Color.ink)
            .padding(EdgeInsets(top: 22, leading: 10, bottom: 20, trailing: 10))
            .frame(width: 112)
            .frame(minHeight: 360, alignment: .top)
            .background(isNow ? Color.paper : Color.clear)
            .overlay(alignment: .top) { if isNow { Rectangle().fill(Color.persimmon).frame(height: 2) } }
            .overlay(alignment: .trailing) { Rectangle().fill(Color.hairline).frame(width: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Season \(s.number), \(s.english), \(Seasons.rangeLabel(s, year: year))" + (future ? ", still to come" : ", \(inked) of 5 days written"))
    }
}

// MARK: - One little season, as a five-day spread

struct SeasonSpreadView: View {
    @Environment(AppModel.self) private var app
    let number: Int
    let year: Int

    var body: some View {
        let season = Seasons.all[number - 1]
        PageColumn(maxWidth: 960, top: 40) {
            nav(season)
            spread(season, forImage: false)
            footer(season)
        }
    }

    private func nav(_ s: LittleSeason) -> some View {
        HStack {
            Button {
                app.journalTab = .seasons
                app.go(.journal)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                    Text("All seasons").font(Typeface.sans(13, weight: .medium))
                }
                .foregroundStyle(Color.ink2)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
            HStack(spacing: 4) {
                let prev = s.number == 1 ? (72, year - 1) : (s.number - 1, year)
                let next = s.number == 72 ? (1, year + 1) : (s.number + 1, year)
                Button { app.go(.season(number: prev.0, year: prev.1)) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(CircleIconButtonStyle())
                    .accessibilityLabel("Previous season, \(Seasons.all[prev.0 - 1].english)")
                Button { app.go(.season(number: next.0, year: next.1)) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(CircleIconButtonStyle())
                    .accessibilityLabel("Next season, \(Seasons.all[next.0 - 1].english)")
            }
        }
        .padding(.bottom, 36)
    }

    /// The spread itself (also rendered to an image for "Save spread as image…").
    @ViewBuilder
    func spread(_ s: LittleSeason, forImage: Bool) -> some View {
        let days = Seasons.days(of: s, year: year)
        let written = min(5, days.filter { app.store.isWritten($0) }.count)
        let soFar = days.filter { $0 <= app.todayKey }.count
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 36) {
                MotifView(kind: s.motif, inked: days.first.map { $0 > app.todayKey } == true ? -1 : written, size: 150)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Little season \(s.number) of 72 · \(s.term.english)").trackedCaps()
                    Text(s.english)
                        .font(Typeface.serif(42, italic: true))
                        .tracking(-0.4)
                        .foregroundStyle(Color.ink)
                    HStack(spacing: 0) {
                        Text(s.japanese).font(Typeface.mincho(15)).foregroundStyle(Color.ink)
                            .help(Gloss.text(for: s.japanese) ?? s.english)
                        Text(" · \(Seasons.rangeLabel(s, year: year, long: true)) · \(written) of \(min(5, days.count)) days\(soFar < days.count && soFar > 0 ? " so far" : "")")
                            .font(Typeface.sans(13)).foregroundStyle(Color.inkSoft)
                    }
                }
                Spacer(minLength: 0)
                VerticalText(text: "\(s.term.japanese)　\(s.phase)", size: 15)
            }
            .padding(.bottom, 36)
            .overlay(alignment: .bottom) { HairlineDivider() }

            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element) { i, k in
                    dayColumn(k, last: i == days.count - 1, forImage: forImage)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .overlay(alignment: .bottom) { HairlineDivider() }
        }
        .background(forImage ? Color.ivory : Color.clear)
    }

    private func dayColumn(_ k: String, last: Bool, forImage: Bool) -> some View {
        let e = app.store.entry(k)
        let date = DayKey.date(from: k) ?? Date()
        let isToday = k == app.todayKey
        let future = k > app.todayKey
        let written = e.hasContent
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fmt.dayNum.string(from: date))
                    .font(Typeface.mincho(34))
                    .foregroundStyle(written || isToday ? Color.ink : Color.dim)
                Text(Fmt.weekdayShort.string(from: date) + (isToday ? " · Today" : ""))
                    .trackedCaps(11, color: isToday ? .persimmonDeep : .inkSoft, tracking: 0.14)
            }
            if let p = e.photos.first, let f = p.file {
                ThumbView(url: app.store.mediaURL(f, in: k), maxPixel: 600)
                    .aspectRatio(4 / 5, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            let words = e.plainText.isEmpty ? (e.voices.compactMap(\.transcript).first { !$0.isEmpty } ?? "") : e.plainText
            if !words.isEmpty || !e.title.isEmpty {
                Text(e.title.isEmpty ? words : (words.isEmpty ? e.title : "\(e.title). \(words)"))
                    .font(Typeface.serif(16))
                    .lineSpacing(4)
                    .lineLimit(7)
                    .foregroundStyle(Color.ink)
            }
            if let v = e.voices.first {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill").font(.system(size: 9))
                        .foregroundStyle(Color.paper)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.ink))
                    Text(v.duration.clock).font(Typeface.sans(12)).foregroundStyle(Color.ink2)
                }
                .padding(.leading, 4)
                .padding(.trailing, 12)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.paper))
                .overlay(Capsule().inset(by: 0.5).stroke(Color.hairline, lineWidth: 1))
            }
            if !written && !isToday && !future {
                Text("A quiet day.").font(Typeface.serif(15, italic: true)).foregroundStyle(Color.meta)
            }
            if isToday && !written && !forImage {
                Button("Write today") { app.openToday() }.buttonStyle(PersimmonPillStyle())
            }
        }
        .padding(EdgeInsets(top: 24, leading: 16, bottom: 28, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: 380, maxHeight: .infinity, alignment: .topLeading)
        .background(isToday ? Color.paper : Color.clear)
        .overlay(alignment: .trailing) { if !last { Rectangle().fill(Color.hairline).frame(width: 1) } }
        .contentShape(Rectangle())
        .onTapGesture { if !forImage && (written || !future) { app.go(.day(k)) } }
    }

    private func footer(_ s: LittleSeason) -> some View {
        let days = Seasons.days(of: s, year: year)
        let written = days.filter { app.store.isWritten($0) }.count
        var line = ""
        if let i = days.firstIndex(of: app.todayKey) {
            let left = days.count - 1 - i
            let todayWritten = app.store.isWritten(app.todayKey)
            if left == 0 {
                line = todayWritten ? "Season ends tonight." : "Season ends tonight. Write today to add the \((written + 1).ordinalWord) stroke."
            } else {
                line = todayWritten ? "\(left) more day\(left == 1 ? "" : "s") in this season." :
                    "Write today to add the \((min(5, written + 1)).ordinalWord) stroke."
            }
        } else if days.first ?? "" > app.todayKey {
            line = "This little season begins on \(Seasons.rangeLabel(s, year: year, long: true).components(separatedBy: " – ").first ?? "")."
        } else {
            line = written >= 5 ? "Drawn in full." : "\(written) of 5 strokes inked."
        }
        return HStack {
            Text(line).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            Spacer()
            Button("Save spread as image…") { saveImage(s) }.buttonStyle(OutlineButtonStyle(height: 40))
        }
        .padding(.top, 22)
    }

    @MainActor
    private func saveImage(_ s: LittleSeason) {
        let content = spread(s, forImage: true)
            .padding(48)
            .frame(width: 1100)
            .background(Color.ivory)
            .environment(app)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let img = renderer.nsImage, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Hibi — \(s.english).png"
        panel.begin { resp in
            if resp == .OK, let url = panel.url { try? png.write(to: url) }
        }
    }
}
