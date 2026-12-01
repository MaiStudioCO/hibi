import SwiftUI

struct SearchView: View {
    @Environment(AppModel.self) private var app
    @FocusState private var focused: Bool
    @State private var filter: Filter = .all
    @State private var meaning: [MeaningSearch.Result] = []
    @State private var meaningQuery = ""

    enum Filter: String, CaseIterable {
        case all = "All", writing = "Writing", voice = "Voice", photos = "Photos", notes = "Notes"
    }

    struct Hit: Identifiable {
        let id = UUID()
        let key: String
        let title: String
        let kind: String
        let filter: Filter
        let pre: String
        let match: String
        let post: String
    }

    var body: some View {
        @Bindable var app = app
        let hits = results(app.searchQuery)
        let shown = hits.filter { filter == .all || $0.filter == filter }
        let exactDays = Set(shown.map(\.key))
        let close = meaningQuery == app.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            ? meaning.filter { !exactDays.contains($0.key) && (filter == .all || Self.filter(for: $0.kind) == filter) }
            : []
        let days = exactDays.count + close.count
        let count = shown.count + close.count

        PageColumn(maxWidth: 720) {
            HStack(spacing: 14) {
                Image(systemName: "magnifyingglass").font(.system(size: 20)).foregroundStyle(Color.inkSoft)
                TextField("Search your journal", text: $app.searchQuery)
                    .textFieldStyle(.plain)
                    .font(Typeface.serif(34))
                    .foregroundStyle(Color.ink)
                    .focused($focused)
                    .onExitCommand { app.searchQuery = ""; app.openToday() }
                Text("esc").font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 14)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: 1.5) }

            HStack {
                HStack(spacing: 6) {
                    ForEach(Filter.allCases, id: \.self) { f in
                        Button(f.rawValue) { filter = f }.buttonStyle(ChipStyle(selected: filter == f))
                    }
                }
                Spacer()
                if !app.searchQuery.isEmpty {
                    Text("\(count) result\(count == 1 ? "" : "s") in \(days) day\(days == 1 ? "" : "s")")
                        .font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 8)

            LazyVStack(spacing: 0) {
                ForEach(shown) { hit in
                    Button { app.go(.day(hit.key)) } label: { row(hit) }
                        .buttonStyle(.plain)
                        .overlay(alignment: .bottom) { HairlineDivider() }
                }
            }

            if !close.isEmpty {
                SectionRule(title: shown.isEmpty ? "Close in meaning" : "Also close in meaning")
                    .padding(.top, shown.isEmpty ? 18 : 36)
                    .padding(.bottom, 2)
                LazyVStack(spacing: 0) {
                    ForEach(close) { r in
                        Button { app.go(.day(r.key)) } label: { meaningRow(r) }
                            .buttonStyle(.plain)
                            .overlay(alignment: .bottom) { HairlineDivider() }
                    }
                }
            }

            if !app.searchQuery.isEmpty && shown.isEmpty && close.isEmpty {
                EmptyJournal(text: "Nothing found for “\(app.searchQuery)”.")
            }

            HStack(spacing: 10) {
                Image(systemName: "lock").font(.system(size: 11))
                Text(footer)
            }
            .font(Typeface.sans(12))
            .foregroundStyle(Color.inkSoft)
            .padding(.top, 28)
        }
        .onAppear { focused = true; app.meaning.refresh() }
        .task(id: "\(app.searchQuery)|\(app.meaning.indexedDays)|\(app.meaning.isReady)") {
            let q = app.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            guard app.meaning.isReady, q.count >= 2 else { meaning = []; meaningQuery = q; return }
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            let found = await app.meaning.search(q)
            if Task.isCancelled { return }
            meaning = found
            meaningQuery = q
        }
        .onChange(of: app.focusToken) { _, _ in focused = true }
    }

    private func row(_ hit: Hit) -> some View {
        let d = DayKey.date(from: hit.key) ?? Date()
        return HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Fmt.shortDay.string(from: d)).font(Typeface.sans(13, weight: .medium))
                Text(Fmt.year.string(from: d)).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
            .frame(width: 96, alignment: .leading)
            .padding(.top, 3)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(hit.title).font(Typeface.serif(20, weight: .medium))
                    Text(hit.kind).trackedCaps(11, color: .inkSoft, tracking: 0.12)
                }
                Text(highlighted(hit))
                    .font(Typeface.serif(17))
                    .lineSpacing(4)
                    .foregroundStyle(Color.ink2)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 22)
        .contentShape(Rectangle())
    }

    private var footer: String {
        var parts = ["Search runs on this Mac only."]
        if app.meaning.enabled {
            parts.append("It also finds days that are about the same thing, in Turkish or English, even in other words.")
        }
        parts.append(app.transcriber.enabled
                     ? "What you said in voice notes is included."
                     : "Voice notes are found by their titles — turn on transcription in Settings to search what you said.")
        if !app.meaning.enabled {
            parts.append("Turn on search by meaning in Settings to find days by what they’re about.")
        }
        return parts.joined(separator: " ")
    }

    private static func filter(for kind: BlockKind?) -> Filter {
        switch kind {
        case .voice: return .voice
        case .photo: return .photos
        case .note: return .notes
        default: return .writing
        }
    }

    private func meaningRow(_ r: MeaningSearch.Result) -> some View {
        let e = app.store.entry(r.key)
        let title = e.title.isEmpty ? Fmt.longDay.string(from: e.date) : e.title
        let kind: String = switch r.kind {
        case .voice: "Voice"
        case .photo: "Photo"
        case .note: "Note"
        case nil: "Title"
        default: "Writing"
        }
        var text = r.text.replacingOccurrences(of: "\n", with: " ")
        if text.count > 220 { text = String(text.prefix(220)).trimmingCharacters(in: .whitespaces) + "…" }
        let d = e.date
        return HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Fmt.shortDay.string(from: d)).font(Typeface.sans(13, weight: .medium))
                Text(Fmt.year.string(from: d)).font(Typeface.sans(12)).foregroundStyle(Color.inkSoft)
            }
            .frame(width: 96, alignment: .leading)
            .padding(.top, 3)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(title).font(Typeface.serif(20, weight: .medium))
                    Text(kind).trackedCaps(11, color: .inkSoft, tracking: 0.12)
                }
                Text(text)
                    .font(Typeface.serif(17))
                    .lineSpacing(4)
                    .foregroundStyle(Color.ink2)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 22)
        .contentShape(Rectangle())
    }

    private func highlighted(_ hit: Hit) -> AttributedString {
        var match = AttributedString(hit.match)
        match.backgroundColor = .persimmonWash
        match.foregroundColor = .persimmonDeep
        return AttributedString(hit.pre) + match + AttributedString(hit.post)
    }

    // MARK: Matching

    private func results(_ q: String) -> [Hit] {
        let query = q.trimmingCharacters(in: .whitespaces)
        guard query.count >= 1 else { return [] }
        var out: [Hit] = []
        for e in app.store.writtenEntries {
            let title = e.title.isEmpty ? (e.plainText.isEmpty ? Fmt.longDay.string(from: e.date) : String(e.plainText.prefix(40))) : e.title
            if let m = snippet(e.title, query) {
                out.append(Hit(key: e.id, title: e.title, kind: "Title", filter: .writing, pre: m.0, match: m.1, post: m.2))
            }
            for b in e.blocks {
                switch b.kind {
                case .text:
                    if let m = snippet(b.text, query) {
                        out.append(Hit(key: e.id, title: title, kind: "Writing", filter: .writing, pre: m.0, match: m.1, post: m.2))
                    }
                case .voice:
                    let title = b.title.isEmpty ? "Voice note" : b.title
                    if let m = snippet(b.title, query) ?? snippet(b.transcript ?? "", query) {
                        out.append(Hit(key: e.id, title: title, kind: "Voice · \(b.duration.clock)", filter: .voice, pre: m.0, match: m.1, post: m.2))
                    }
                case .photo:
                    if let m = snippet(b.caption, query) {
                        out.append(Hit(key: e.id, title: title, kind: "Photo", filter: .photos, pre: m.0, match: m.1, post: m.2))
                    }
                case .note:
                    if let m = snippet(b.text, query) {
                        out.append(Hit(key: e.id, title: title, kind: "Note", filter: .notes, pre: m.0, match: m.1, post: m.2))
                    }
                case .sketch:
                    break
                }
            }
        }
        return out
    }

    /// First match that begins a word ("çay" finds "çayı" but "tea" doesn't find "instead").
    private func wordStartRange(of q: String, in text: String) -> Range<String.Index>? {
        var from = text.startIndex
        while let r = text.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
            if r.lowerBound == text.startIndex || !text[text.index(before: r.lowerBound)].isLetter { return r }
            from = text.index(after: r.lowerBound)
        }
        return nil
    }

    /// Splits text around the first match, with a little context before it.
    private func snippet(_ text: String, _ q: String) -> (String, String, String)? {
        guard !text.isEmpty, let r = wordStartRange(of: q, in: text) else { return nil }
        let flat = { (s: Substring) in s.replacingOccurrences(of: "\n", with: " ") }
        var pre = flat(text[text.startIndex..<r.lowerBound])
        if pre.count > 48 { pre = "…" + pre.suffix(44).drop(while: { $0 != " " }).trimmingCharacters(in: .whitespaces) + " " }
        var post = flat(text[r.upperBound...])
        if post.count > 160 { post = String(post.prefix(160)) + "…" }
        return (pre, String(text[r]), post)
    }
}
