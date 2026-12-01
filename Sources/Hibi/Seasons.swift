import Foundation

/// The 72 little seasons (七十二候), each about five days long.
/// A season year runs from Risshun (about 4 February) to the day before the next one.
struct LittleSeason: Identifiable, Hashable {
    let number: Int          // 1…72
    let japanese: String     // 朔風払葉
    let english: String      // North wind sweeps the leaves
    let month: Int           // start month
    let day: Int             // start day
    let motif: MotifKind

    var id: Int { number }

    /// The solar term (二十四節気) this little season belongs to.
    var term: SolarTerm { SolarTerm.all[(number - 1) / 3] }
    /// 初候, 次候 or 末候.
    var phase: String { ["初候", "次候", "末候"][(number - 1) % 3] }
}

struct SolarTerm {
    let japanese: String
    let english: String
    static let all: [SolarTerm] = [
        .init(japanese: "立春", english: "Spring begins"),
        .init(japanese: "雨水", english: "Rainwater"),
        .init(japanese: "啓蟄", english: "Insects awaken"),
        .init(japanese: "春分", english: "Spring equinox"),
        .init(japanese: "清明", english: "Pure and clear"),
        .init(japanese: "穀雨", english: "Grain rain"),
        .init(japanese: "立夏", english: "Summer begins"),
        .init(japanese: "小満", english: "Lesser ripening"),
        .init(japanese: "芒種", english: "Grain in ear"),
        .init(japanese: "夏至", english: "Summer solstice"),
        .init(japanese: "小暑", english: "Lesser heat"),
        .init(japanese: "大暑", english: "Greater heat"),
        .init(japanese: "立秋", english: "Autumn begins"),
        .init(japanese: "処暑", english: "Heat withdraws"),
        .init(japanese: "白露", english: "White dew"),
        .init(japanese: "秋分", english: "Autumn equinox"),
        .init(japanese: "寒露", english: "Cold dew"),
        .init(japanese: "霜降", english: "Frost falls"),
        .init(japanese: "立冬", english: "Winter begins"),
        .init(japanese: "小雪", english: "Light snow"),
        .init(japanese: "大雪", english: "Heavy snow"),
        .init(japanese: "冬至", english: "Winter solstice"),
        .init(japanese: "小寒", english: "Lesser cold"),
        .init(japanese: "大寒", english: "Greater cold"),
    ]
}

enum Seasons {
    static let all: [LittleSeason] = [
        .init(number: 1, japanese: "東風解凍", english: "East wind melts the ice", month: 2, day: 4, motif: .thaw),
        .init(number: 2, japanese: "黄鶯睍睆", english: "Bush warblers sing in the hills", month: 2, day: 9, motif: .bird),
        .init(number: 3, japanese: "魚上氷", english: "Fish rise from the ice", month: 2, day: 14, motif: .fish),
        .init(number: 4, japanese: "土脉潤起", english: "Rain wakes the soil", month: 2, day: 19, motif: .rain),
        .init(number: 5, japanese: "霞始靆", english: "Mist begins to linger", month: 2, day: 24, motif: .mist),
        .init(number: 6, japanese: "草木萌動", english: "Grass sprouts, trees bud", month: 3, day: 1, motif: .sprout),
        .init(number: 7, japanese: "蟄虫啓戸", english: "Sleeping insects open their doors", month: 3, day: 6, motif: .insect),
        .init(number: 8, japanese: "桃始笑", english: "First peach blossoms", month: 3, day: 11, motif: .blossom),
        .init(number: 9, japanese: "菜虫化蝶", english: "Caterpillars become butterflies", month: 3, day: 16, motif: .insect),
        .init(number: 10, japanese: "雀始巣", english: "Sparrows begin to nest", month: 3, day: 21, motif: .bird),
        .init(number: 11, japanese: "櫻始開", english: "First cherry blossoms", month: 3, day: 26, motif: .blossom),
        .init(number: 12, japanese: "雷乃発声", english: "Distant thunder", month: 3, day: 31, motif: .thunder),
        .init(number: 13, japanese: "玄鳥至", english: "Swallows return", month: 4, day: 5, motif: .bird),
        .init(number: 14, japanese: "鴻雁北", english: "Wild geese fly north", month: 4, day: 10, motif: .bird),
        .init(number: 15, japanese: "虹始見", english: "First rainbows", month: 4, day: 15, motif: .rainbow),
        .init(number: 16, japanese: "葭始生", english: "Reeds begin to sprout", month: 4, day: 20, motif: .sprout),
        .init(number: 17, japanese: "霜止出苗", english: "Last frost, rice seedlings grow", month: 4, day: 25, motif: .sprout),
        .init(number: 18, japanese: "牡丹華", english: "Peonies bloom", month: 4, day: 30, motif: .camellia),
        .init(number: 19, japanese: "蛙始鳴", english: "Frogs begin to sing", month: 5, day: 5, motif: .pond),
        .init(number: 20, japanese: "蚯蚓出", english: "Worms surface", month: 5, day: 10, motif: .sprout),
        .init(number: 21, japanese: "竹笋生", english: "Bamboo shoots appear", month: 5, day: 15, motif: .sprout),
        .init(number: 22, japanese: "蚕起食桑", english: "Silkworms feast on mulberry", month: 5, day: 21, motif: .insect),
        .init(number: 23, japanese: "紅花栄", english: "Safflowers bloom", month: 5, day: 26, motif: .blossom),
        .init(number: 24, japanese: "麦秋至", english: "Wheat ripens", month: 5, day: 31, motif: .grain),
        .init(number: 25, japanese: "蟷螂生", english: "Praying mantises hatch", month: 6, day: 6, motif: .insect),
        .init(number: 26, japanese: "腐草為螢", english: "Fireflies rise from the grass", month: 6, day: 11, motif: .insect),
        .init(number: 27, japanese: "梅子黄", english: "Plums turn yellow", month: 6, day: 16, motif: .citrus),
        .init(number: 28, japanese: "乃東枯", english: "Self-heal withers", month: 6, day: 21, motif: .sprout),
        .init(number: 29, japanese: "菖蒲華", english: "Irises bloom", month: 6, day: 26, motif: .blossom),
        .init(number: 30, japanese: "半夏生", english: "Crow-dipper sprouts", month: 7, day: 2, motif: .sprout),
        .init(number: 31, japanese: "温風至", english: "Warm winds blow", month: 7, day: 7, motif: .sun),
        .init(number: 32, japanese: "蓮始開", english: "First lotus flowers", month: 7, day: 12, motif: .pond),
        .init(number: 33, japanese: "鷹乃学習", english: "Young hawks learn to fly", month: 7, day: 17, motif: .bird),
        .init(number: 34, japanese: "桐始結花", english: "Paulownia sets its seeds", month: 7, day: 23, motif: .blossom),
        .init(number: 35, japanese: "土潤溽暑", english: "Damp earth, humid air", month: 7, day: 28, motif: .mist),
        .init(number: 36, japanese: "大雨時行", english: "Great rains, now and then", month: 8, day: 2, motif: .rain),
        .init(number: 37, japanese: "涼風至", english: "Cool winds blow", month: 8, day: 7, motif: .wind),
        .init(number: 38, japanese: "寒蝉鳴", english: "Evening cicadas sing", month: 8, day: 13, motif: .insect),
        .init(number: 39, japanese: "蒙霧升降", english: "Thick fog settles", month: 8, day: 18, motif: .mist),
        .init(number: 40, japanese: "綿柎開", english: "Cotton bolls open", month: 8, day: 23, motif: .blossom),
        .init(number: 41, japanese: "天地始粛", english: "The heat begins to ease", month: 8, day: 28, motif: .sun),
        .init(number: 42, japanese: "禾乃登", english: "Rice ripens", month: 9, day: 2, motif: .grain),
        .init(number: 43, japanese: "草露白", english: "Dew glistens on the grass", month: 9, day: 8, motif: .dew),
        .init(number: 44, japanese: "鶺鴒鳴", english: "Wagtails sing", month: 9, day: 13, motif: .bird),
        .init(number: 45, japanese: "玄鳥去", english: "Swallows leave", month: 9, day: 18, motif: .bird),
        .init(number: 46, japanese: "雷乃収声", english: "Thunder falls quiet", month: 9, day: 23, motif: .thunder),
        .init(number: 47, japanese: "蟄虫坏戸", english: "Insects close their doors", month: 9, day: 28, motif: .insect),
        .init(number: 48, japanese: "水始涸", english: "Fields are drained", month: 10, day: 3, motif: .pond),
        .init(number: 49, japanese: "鴻雁来", english: "Wild geese return", month: 10, day: 8, motif: .bird),
        .init(number: 50, japanese: "菊花開", english: "Chrysanthemums bloom", month: 10, day: 13, motif: .blossom),
        .init(number: 51, japanese: "蟋蟀在戸", english: "Crickets chirp by the door", month: 10, day: 18, motif: .insect),
        .init(number: 52, japanese: "霜始降", english: "First frost", month: 10, day: 23, motif: .frost),
        .init(number: 53, japanese: "霎時施", english: "Light rains, now and then", month: 10, day: 28, motif: .rain),
        .init(number: 54, japanese: "楓蔦黄", english: "Maple and ivy turn yellow", month: 11, day: 2, motif: .maple),
        .init(number: 55, japanese: "山茶始開", english: "Camellias begin to bloom", month: 11, day: 7, motif: .camellia),
        .init(number: 56, japanese: "地始凍", english: "The land begins to freeze", month: 11, day: 12, motif: .freeze),
        .init(number: 57, japanese: "金盞香", english: "Daffodils bloom", month: 11, day: 17, motif: .daffodil),
        .init(number: 58, japanese: "虹蔵不見", english: "Rainbows hide", month: 11, day: 22, motif: .rainbow),
        .init(number: 59, japanese: "朔風払葉", english: "North wind sweeps the leaves", month: 11, day: 27, motif: .wind),
        .init(number: 60, japanese: "橘始黄", english: "Citrus begins to yellow", month: 12, day: 2, motif: .citrus),
        .init(number: 61, japanese: "閉塞成冬", english: "Skies close, winter sets in", month: 12, day: 7, motif: .closedsky),
        .init(number: 62, japanese: "熊蟄穴", english: "Bears settle into their dens", month: 12, day: 12, motif: .moon),
        .init(number: 63, japanese: "鱖魚群", english: "Salmon gather upstream", month: 12, day: 16, motif: .fish),
        .init(number: 64, japanese: "乃東生", english: "Self-heal sprouts", month: 12, day: 21, motif: .sprout),
        .init(number: 65, japanese: "麋角解", english: "Deer shed their antlers", month: 12, day: 26, motif: .moon),
        .init(number: 66, japanese: "雪下出麦", english: "Wheat sprouts under snow", month: 12, day: 31, motif: .grain),
        .init(number: 67, japanese: "芹乃栄", english: "Parsley flourishes", month: 1, day: 5, motif: .sprout),
        .init(number: 68, japanese: "水泉動", english: "Springs begin to stir", month: 1, day: 10, motif: .pond),
        .init(number: 69, japanese: "雉始雊", english: "Pheasants begin to call", month: 1, day: 15, motif: .bird),
        .init(number: 70, japanese: "款冬華", english: "Butterburs bud", month: 1, day: 20, motif: .blossom),
        .init(number: 71, japanese: "水沢腹堅", english: "Ice thickens on the streams", month: 1, day: 25, motif: .freeze),
        .init(number: 72, japanese: "鶏始乳", english: "Hens begin to lay", month: 1, day: 30, motif: .bird),
    ]

    /// The season year a date belongs to (2026 runs from 4 Feb 2026 to 3 Feb 2027).
    static func seasonYear(for date: Date) -> Int {
        let c = DayKey.calendar.dateComponents([.year, .month, .day], from: date)
        let y = c.year ?? 2026
        if (c.month ?? 1) < 2 || ((c.month ?? 1) == 2 && (c.day ?? 1) < 4) { return y - 1 }
        return y
    }

    /// Start date of a little season in a given season year.
    static func start(of season: LittleSeason, year: Int) -> Date {
        let calYear = season.month < 2 || (season.month == 2 && season.day < 4) ? year + 1 : year
        return DayKey.calendar.date(from: DateComponents(year: calYear, month: season.month, day: season.day))!
    }

    /// The days of a little season, as day keys.
    static func days(of season: LittleSeason, year: Int) -> [String] {
        let start = start(of: season, year: year)
        let end: Date
        if season.number == 72 {
            end = Self.start(of: all[0], year: year + 1)
        } else {
            end = Self.start(of: all[season.number], year: year)
        }
        var keys: [String] = []
        var d = start
        while d < end {
            keys.append(DayKey.key(for: d))
            d = DayKey.calendar.date(byAdding: .day, value: 1, to: d)!
        }
        return keys
    }

    static func current(for date: Date = Date()) -> (season: LittleSeason, year: Int) {
        let year = seasonYear(for: date)
        let day = DayKey.calendar.startOfDay(for: date)
        var found = all[0]
        for s in all where start(of: s, year: year) <= day { found = s }
        return (found, year)
    }

    /// "27 Nov – 1 Dec"
    static func rangeLabel(_ season: LittleSeason, year: Int, long: Bool = false) -> String {
        let days = days(of: season, year: year)
        guard let first = days.first.flatMap(DayKey.date), let last = days.last.flatMap(DayKey.date) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        let sameMonth = DayKey.calendar.component(.month, from: first) == DayKey.calendar.component(.month, from: last)
        f.dateFormat = long ? "d MMMM" : "d MMM"
        let end = f.string(from: last)
        if sameMonth {
            return "\(DayKey.calendar.component(.day, from: first)) – \(end)"
        }
        return "\(f.string(from: first)) – \(end)"
    }
}

// MARK: - Spellings for the year view

enum NumberWords {
    static func spelled(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .spellOut
        f.locale = Locale(identifier: "en_GB")
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
