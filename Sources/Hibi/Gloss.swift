import Foundation

/// Plain-English meanings for the Japanese shown around Hibi, used as hover tooltips.
enum Gloss {
    static func text(for japanese: String) -> String? {
        let s = japanese.trimmingCharacters(in: .whitespaces)
        if s == "日々" {
            return "日々 · hibi\nDay after day: everyday life. 々 repeats the sign before it, so this is 日日, “day, day”."
        }
        if let season = Seasons.all.first(where: { $0.japanese == s }) {
            return "\(season.japanese) · \(season.english)\nLittle season \(season.number) of 72: the \(phaseWord(season.number)) five days of \(season.term.japanese), \(season.term.english)."
        }
        if let term = SolarTerm.all.first(where: { $0.japanese == s }) {
            return "\(term.japanese) · \(term.english)\nOne of the 24 solar terms, each about fifteen days long."
        }
        if let i = phases.firstIndex(of: s) {
            return "\(s) · \(phaseNames[i]) phase\nThe \(phaseNames[i]) of a solar term’s three little seasons."
        }
        // "小雪　次候": a solar term and its phase, as on the season spread.
        let parts = s.split(whereSeparator: { $0 == "　" || $0 == " " }).map(String.init)
        if parts.count == 2, let term = SolarTerm.all.first(where: { $0.japanese == parts[0] }),
           let i = phases.firstIndex(of: parts[1]) {
            return "\(term.japanese) \(parts[1]) · \(term.english), \(phaseNames[i]) phase\nEach of the 24 solar terms holds three little seasons: 初候 first, 次候 middle, 末候 last."
        }
        if let date = dateGloss(s) { return date }
        return nil
    }

    private static let phases = ["初候", "次候", "末候"]
    private static let phaseNames = ["first", "middle", "last"]
    private static func phaseWord(_ number: Int) -> String { phaseNames[(number - 1) % 3] }

    /// The old month names: reading, the month it stands for, and its usual meaning.
    static let months: [(reading: String, month: String, meaning: String)] = [
        ("Mutsuki", "January", "the month of togetherness, when family gathers"),
        ("Kisaragi", "February", "the month of putting on extra layers"),
        ("Yayoi", "March", "the month when things grow"),
        ("Uzuki", "April", "the month of the deutzia flower"),
        ("Satsuki", "May", "the rice-planting month"),
        ("Minazuki", "June", "the month of water, when the fields are flooded"),
        ("Fumizuki", "July", "the month of letters and poems"),
        ("Hazuki", "August", "the month of leaves"),
        ("Nagatsuki", "September", "the month of long nights"),
        ("Kannazuki", "October", "the month when the gods are away"),
        ("Shimotsuki", "November", "the frost month"),
        ("Shiwasu", "December", "when even teachers run, the year’s end is so busy"),
    ]

    /// "霜月三十日" → "Shimotsuki, the 30th …"
    private static func dateGloss(_ s: String) -> String? {
        for (i, name) in JapaneseDate.months.enumerated() where s.hasPrefix(name) {
            let rest = String(s.dropFirst(name.count))
            guard let day = (1...31).first(where: { JapaneseDate.kanjiNumber($0) + "日" == rest }) else { return nil }
            let m = months[i]
            return "\(s) · \(m.reading), the \(ordinal(day))\n\(name) (\(m.reading)) is the old name for \(m.month): \(m.meaning)."
        }
        return nil
    }

    private static func ordinal(_ n: Int) -> String {
        let suffix: String
        switch (n % 10, n % 100) {
        case (_, 11...13): suffix = "th"
        case (1, _): suffix = "st"
        case (2, _): suffix = "nd"
        case (3, _): suffix = "rd"
        default: suffix = "th"
        }
        return "\(n)\(suffix)"
    }
}
