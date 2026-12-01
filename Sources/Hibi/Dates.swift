import Foundation

enum DayKey {
    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2 // Monday
        return c
    }()

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(for date: Date) -> String { keyFormatter.string(from: date) }
    static func date(from key: String) -> Date? { keyFormatter.date(from: key) }
    static var today: String { key(for: Date()) }

    static func adding(days: Int, to key: String) -> String {
        guard let d = date(from: key), let n = calendar.date(byAdding: .day, value: days, to: d) else { return key }
        return self.key(for: n)
    }
}

enum Fmt {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = format
        return f
    }

    static let weekday = make("EEEE")          // Monday
    static let weekdayShort = make("EEE")      // Mon
    static let monthYear = make("MMMM yyyy")   // November 2026
    static let month = make("MMMM")            // November
    static let dayNum = make("d")              // 30
    static let time = make("HH:mm")           // 08:12
    static let dayMonth = make("d MMMM")       // 28 November
    static let shortDay = make("EEE d MMM")    // Mon 30 Nov
    static let year = make("yyyy")
    static let longDay = make("EEEE d MMMM")   // Monday 30 November
    static let monthShort = make("MMM")        // Nov

    /// "Saturday 28 November, 21:04"
    static func backupStamp(_ d: Date) -> String { "\(longDay.string(from: d)), \(time.string(from: d))" }

    /// "Saturday", "Today", "Yesterday", or "28 November".
    static func relativeDay(_ d: Date) -> String {
        let cal = DayKey.calendar
        if cal.isDateInToday(d) { return "today" }
        if cal.isDateInYesterday(d) { return "yesterday" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day ?? 99
        if days < 7 { return weekday.string(from: d) }
        return dayMonth.string(from: d)
    }
}

/// The traditional Japanese date line, e.g. 霜月三十日.
enum JapaneseDate {
    static let months = ["睦月", "如月", "弥生", "卯月", "皐月", "水無月", "文月", "葉月", "長月", "神無月", "霜月", "師走"]
    private static let digits = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]

    static func kanjiNumber(_ n: Int) -> String {
        if n < 10 { return digits[n] }
        let tens = n / 10, ones = n % 10
        return (tens == 1 ? "" : digits[tens]) + "十" + digits[ones]
    }

    static func line(for date: Date) -> String {
        let c = DayKey.calendar.dateComponents([.month, .day], from: date)
        return months[(c.month ?? 1) - 1] + kanjiNumber(c.day ?? 1) + "日"
    }
}

extension Int {
    var ordinalWord: String {
        ["zeroth", "first", "second", "third", "fourth", "fifth", "sixth"][Swift.min(Swift.max(self, 0), 6)]
    }
}
