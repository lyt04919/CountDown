import Foundation

// MARK: - 原生公农历与精准二十四节气转换引擎
struct LunarCalendarHelper {
    private static let chineseCalendar = Calendar(identifier: .chinese)
    private static let gregorianCalendar = Calendar(identifier: .gregorian)

    static let lunarMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月"
    ]

    static let lunarDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    static func lunarComponents(from date: Date) -> (year: Int, month: Int, day: Int, isLeap: Bool) {
        let gregYear = gregorianCalendar.component(.year, from: date)
        let comps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: date)
        let m = max(1, min(12, comps.month ?? 1))
        let d = max(1, min(30, comps.day ?? 1))
        let isLeap = comps.isLeapMonth ?? false
        return (gregYear, m, d, isLeap)
    }

    static func gregorianDateFromLunar(lunarYear: Int, lunarMonth: Int, lunarDay: Int, isLeap: Bool = false) -> Date {
        if let d = findGregorianDate(lunarYear: lunarYear, lunarMonth: lunarMonth, lunarDay: lunarDay, isLeap: isLeap) {
            return d
        }
        return gregorianCalendar.date(from: DateComponents(year: lunarYear, month: lunarMonth, day: min(28, lunarDay))) ?? Date()
    }

    // MARK: - 静态复用 DateFormatter（极大避免每秒及每次滑动时的重复实例化）
    static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    static let monthDayWeekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEE"
        return f
    }()

    static let shortMonthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    /// 获取某天的农历简短显示（如“廿四”，初一显示月份如“十月”）
    static func shortLunarString(for date: Date) -> String {
        let comps = chineseCalendar.dateComponents([.month, .day], from: date)
        guard let m = comps.month, let d = comps.day,
              m >= 1, m <= 12, d >= 1, d <= 30 else {
            return ""
        }
        if d == 1 {
            let prefix = (comps.isLeapMonth == true) ? "闰" : ""
            return prefix + lunarMonths[m - 1]
        }
        return lunarDays[d - 1]
    }

    /// 获取完整农历月日文本（如“九月廿四” - 用于顶部时钟栏）
    static func fullLunarMonthDay(for date: Date) -> String {
        let comps = chineseCalendar.dateComponents([.month, .day], from: date)
        guard let m = comps.month, let d = comps.day,
              m >= 1, m <= 12, d >= 1, d <= 30 else {
            return ""
        }
        let prefix = (comps.isLeapMonth == true) ? "闰" : ""
        return "\(prefix)\(lunarMonths[m - 1])\(lunarDays[d - 1])"
    }

    // MARK: - 农历按年重复推算算法
    /// 推算农历某月某日在 referenceDate 当年或下一年的下一次公历落点
    static func nextLunarOccurrence(targetDate: Date, referenceDate: Date) -> Date {
        let targetComps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: targetDate)
        guard let tMonth = targetComps.month, let tDay = targetComps.day else {
            return targetDate
        }
        let isLeap = targetComps.isLeapMonth ?? false

        let startOfToday = gregorianCalendar.startOfDay(for: referenceDate)
        let refYear = gregorianCalendar.component(.year, from: referenceDate)

        // 探测当年、下一年、再下一年的农历公历对应日
        for yearOffset in 0...2 {
            let candidateGregYear = refYear + yearOffset
            // 在公历该年里查找匹配的农历日期
            if let matched = findGregorianDate(lunarYear: candidateGregYear, lunarMonth: tMonth, lunarDay: tDay, isLeap: isLeap) {
                if gregorianCalendar.startOfDay(for: matched) >= startOfToday {
                    return matched
                }
            }
        }
        return targetDate
    }

    private static func findGregorianDate(lunarYear: Int, lunarMonth: Int, lunarDay: Int, isLeap: Bool) -> Date? {
        guard let approximateDate = gregorianCalendar.date(from: DateComponents(year: lunarYear, month: max(1, min(12, lunarMonth)), day: min(28, lunarDay))) else {
            return nil
        }
        // 在大概日期前后 60 天范围内寻找匹配的农历日
        for offset in -50...50 {
            if let testDate = gregorianCalendar.date(byAdding: .day, value: offset, to: approximateDate) {
                let comps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: testDate)
                if comps.month == lunarMonth && comps.day == lunarDay {
                    if isLeap {
                        if comps.isLeapMonth == true { return testDate }
                    } else {
                        if comps.isLeapMonth != true { return testDate }
                    }
                }
            }
        }
        return nil
    }

    // MARK: - 21 世纪二十四节气天文寿星公式 (2000~2099 年精准计算)
    private struct SolarTermInfo {
        let name: String
        let month: Int
        let cValue: Double
    }

    // 24节气常数表 (21世纪 C 值表)
    private static let termConfigs: [SolarTermInfo] = [
        SolarTermInfo(name: "小寒", month: 1,  cValue: 5.4055),
        SolarTermInfo(name: "大寒", month: 1,  cValue: 20.12),
        SolarTermInfo(name: "立春", month: 2,  cValue: 3.87),
        SolarTermInfo(name: "雨水", month: 2,  cValue: 18.73),
        SolarTermInfo(name: "惊蛰", month: 3,  cValue: 5.63),
        SolarTermInfo(name: "春分", month: 3,  cValue: 20.646),
        SolarTermInfo(name: "清明", month: 4,  cValue: 4.81),
        SolarTermInfo(name: "谷雨", month: 4,  cValue: 20.1),
        SolarTermInfo(name: "立夏", month: 5,  cValue: 5.52),
        SolarTermInfo(name: "小满", month: 5,  cValue: 21.04),
        SolarTermInfo(name: "芒种", month: 6,  cValue: 5.678),
        SolarTermInfo(name: "夏至", month: 6,  cValue: 21.37),
        SolarTermInfo(name: "小暑", month: 7,  cValue: 7.108),
        SolarTermInfo(name: "大暑", month: 7,  cValue: 22.83),
        SolarTermInfo(name: "立秋", month: 8,  cValue: 7.5),
        SolarTermInfo(name: "处暑", month: 8,  cValue: 23.13),
        SolarTermInfo(name: "白露", month: 9,  cValue: 7.646),
        SolarTermInfo(name: "秋分", month: 9,  cValue: 23.042),
        SolarTermInfo(name: "寒露", month: 10, cValue: 8.318),
        SolarTermInfo(name: "霜降", month: 10, cValue: 23.438),
        SolarTermInfo(name: "立冬", month: 11, cValue: 7.438),
        SolarTermInfo(name: "小雪", month: 11, cValue: 22.36),
        SolarTermInfo(name: "大雪", month: 12, cValue: 7.18),
        SolarTermInfo(name: "冬至", month: 12, cValue: 21.94)
    ]

    /// 计算给定日期是否正好是二十四节气
    static func solarTerm(for date: Date) -> String? {
        let cal = gregorianCalendar
        let year = cal.component(.year, from: date)
        let month = cal.component(.month, from: date)
        let day = cal.component(.day, from: date)

        guard year >= 2000 && year <= 2099 else {
            // 兜底常用映射
            return fallbackSolarTerm(month: month, day: day)
        }

        let y = Double(year % 100)
        let d = 0.2422

        for term in termConfigs where term.month == month {
            var calculatedDay = Int(floor(y * d + term.cValue) - floor((y - 1) / 4))

            // 特殊年份个别节气微调偏置（天文修正）
            if year == 2019 && term.name == "小寒" { calculatedDay -= 1 }
            if year == 2084 && term.name == "春分" { calculatedDay += 1 }

            if day == calculatedDay {
                return term.name
            }
        }
        return nil
    }

    private static func fallbackSolarTerm(month: Int, day: Int) -> String? {
        let table: [String: String] = [
            "1-5": "小寒", "1-20": "大寒",
            "2-4": "立春", "2-19": "雨水",
            "3-5": "惊蛰", "3-20": "春分",
            "4-4": "清明", "4-20": "谷雨",
            "5-5": "立夏", "5-21": "小满",
            "6-5": "芒种", "6-21": "夏至",
            "7-7": "小暑", "7-22": "大暑",
            "8-7": "立秋", "8-23": "处暑",
            "9-7": "白露", "9-23": "秋分",
            "10-8": "寒露", "10-23": "霜降",
            "11-7": "立冬", "11-22": "小雪",
            "12-7": "大雪", "12-21": "冬至"
        ]
        return table["\(month)-\(day)"]
    }

    // MARK: - 中国传统节日与重点公历节日查询（统一精简为两字，杜绝日历格子截断）
    static func traditionalFestival(for date: Date) -> String? {
        // 1. 优先判断清明（天文节气兼传统节日）
        if solarTerm(for: date) == "清明" {
            return "清明"
        }

        // 2. 农历传统大节（精简为标准两字）
        let comps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: date)
        if let lm = comps.month, let ld = comps.day, comps.isLeapMonth != true {
            let lunarMap: [String: String] = [
                "1-1": "春节",
                "1-15": "元宵",
                "2-2": "龙头",
                "5-5": "端午",
                "7-7": "七夕",
                "7-15": "中元",
                "8-15": "中秋",
                "9-9": "重阳",
                "10-1": "寒衣",
                "10-15": "下元",
                "12-8": "腊八",
                "12-23": "小年",
                "12-24": "小年"
            ]
            if let fest = lunarMap["\(lm)-\(ld)"] {
                return fest
            }

            // 探测除夕（腊月最后一天：次日农历初一）
            if lm == 12 {
                if let tomorrow = gregorianCalendar.date(byAdding: .day, value: 1, to: date) {
                    let nextComps = chineseCalendar.dateComponents([.month, .day], from: tomorrow)
                    if nextComps.day == 1 {
                        return "除夕"
                    }
                }
            }
        }

        // 3. 公历重点节日（统一严格精简为两字，杜绝日历格子截断与错位）
        let gm = gregorianCalendar.component(.month, from: date)
        let gd = gregorianCalendar.component(.day, from: date)
        let solarMap: [String: String] = [
            "1-1": "元旦",
            "2-14": "情人",
            "3-8": "妇女",
            "5-1": "五一",
            "5-4": "青年",
            "6-1": "儿童",
            "8-1": "建军",
            "9-10": "教师",
            "10-1": "国庆",
            "10-24": "1024",
            "12-24": "平安",
            "12-25": "圣诞"
        ]
        return solarMap["\(gm)-\(gd)"]
    }

    // MARK: - 法定节假日「休 / 班」角标支持 (2024 ~ 2027)
    struct StatutoryHolidayBadge: Equatable {
        let isRest: Bool // true 为放假「休」，false 为补班「班」
        let text: String // "休" 或 "班"
    }

    /// 查询某天是否为中国法定调休假日的「休」或「班」
    @MainActor
    static func statutoryHolidayBadge(for date: Date) -> StatutoryHolidayBadge? {
        if ChinaHolidayService.shared.isOffDay(for: date) {
            return StatutoryHolidayBadge(isRest: true, text: "休")
        }
        if ChinaHolidayService.shared.isMakeupWorkday(for: date) {
            return StatutoryHolidayBadge(isRest: false, text: "班")
        }

        let dateKey = shortDateFormatter.string(from: date)
        if holidayRestSet.contains(dateKey) {
            return StatutoryHolidayBadge(isRest: true, text: "休")
        }
        if holidayWorkSet.contains(dateKey) {
            return StatutoryHolidayBadge(isRest: false, text: "班")
        }
        return nil
    }

    // 2024~2027 放假「休」日期表
    private static let holidayRestSet: Set<String> = [
        // 2024
        "2024-01-01",
        "2024-02-10", "2024-02-11", "2024-02-12", "2024-02-13", "2024-02-14", "2024-02-15", "2024-02-16", "2024-02-17",
        "2024-04-04", "2024-04-05", "2024-04-06",
        "2024-05-01", "2024-05-02", "2024-05-03", "2024-05-04", "2024-05-05",
        "2024-06-08", "2024-06-09", "2024-06-10",
        "2024-09-15", "2024-09-16", "2024-09-17",
        "2024-10-01", "2024-10-02", "2024-10-03", "2024-10-04", "2024-10-05", "2024-10-06", "2024-10-07",

        // 2025
        "2025-01-01",
        "2025-01-28", "2025-01-29", "2025-01-30", "2025-01-31", "2025-02-01", "2025-02-02", "2025-02-03", "2025-02-04",
        "2025-04-04", "2025-04-05", "2025-04-06",
        "2025-05-01", "2025-05-02", "2025-05-03", "2025-05-04", "2025-05-05",
        "2025-05-31", "2025-06-01", "2025-06-02",
        "2025-10-01", "2025-10-02", "2025-10-03", "2025-10-04", "2025-10-05", "2025-10-06", "2025-10-07", "2025-10-08",

        // 2026 (当前系统活跃重点年份)
        "2026-01-01", "2026-01-02", "2026-01-03",
        "2026-02-15", "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19", "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23",
        "2026-04-04", "2026-04-05", "2026-04-06",
        "2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05",
        "2026-06-19", "2026-06-20", "2026-06-21",
        "2026-09-25", "2026-09-26", "2026-09-27",
        "2026-10-01", "2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06", "2026-10-07",

        // 2027
        "2027-01-01", "2027-01-02", "2027-01-03",
        "2027-02-05", "2027-02-06", "2027-02-07", "2027-02-08", "2027-02-09", "2027-02-10", "2027-02-11", "2027-02-12",
        "2027-04-04", "2027-04-05", "2027-04-06",
        "2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04", "2027-05-05",
        "2027-06-08", "2027-06-09", "2027-06-10",
        "2027-10-01", "2027-10-02", "2027-10-03", "2027-10-04", "2027-10-05", "2027-10-06", "2027-10-07"
    ]

    // 2024~2027 调休补班「班」日期表
    private static let holidayWorkSet: Set<String> = [
        // 2024
        "2024-02-04", "2024-02-18",
        "2024-04-07",
        "2024-04-28", "2024-05-11",
        "2024-09-14",
        "2024-09-29", "2024-10-12",

        // 2025
        "2025-01-26", "2025-02-08",
        "2025-04-27",
        "2025-09-28", "2025-10-11",

        // 2026
        "2026-01-04",
        "2026-02-14", "2026-02-28",
        "2026-04-26", "2026-05-09",
        "2026-09-20", "2026-10-10",

        // 2027
        "2027-01-31", "2027-02-20",
        "2027-04-25", "2027-05-08",
        "2027-09-26", "2027-10-09"
    ]
}
