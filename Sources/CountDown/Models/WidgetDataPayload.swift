import Foundation

// MARK: - 重复规则轻量标识（主程序与小组件共享，无需依赖主工程其他文件）
public enum WidgetRepeatRule: String, Codable {
    case none = "不重复"
    case daily = "每天重复"
    case weekly = "每周重复"
    case monthly = "每月重复"
    case yearly = "每年重复 (公历)"
    case lunarYearly = "每年重复 (农历)"
}

// MARK: - 小组件共享倒数日数据结构
public struct WidgetEventItem: Codable, Identifiable, Hashable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let targetDateString: String
    public let targetDate: Date
    public let startDate: Date
    public let repeatRuleRaw: String
    public let isElapsedAnniversary: Bool
    public let includesToday: Bool
    public let isLunar: Bool
    public let daysRemaining: Int
    public let isPast: Bool
    public let categoryName: String
    public let colorHex: String
    public let iconName: String
    public let workingDays: Int?
    public let isPinned: Bool

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, targetDateString, targetDate, startDate
        case repeatRuleRaw, isElapsedAnniversary, includesToday, isLunar
        case daysRemaining, isPast, categoryName, colorHex, iconName
        case workingDays, isPinned
    }

    public init(
        id: String,
        title: String,
        subtitle: String = "",
        targetDateString: String,
        targetDate: Date = Date(),
        startDate: Date = Date(),
        repeatRuleRaw: String = WidgetRepeatRule.none.rawValue,
        isElapsedAnniversary: Bool = false,
        includesToday: Bool = false,
        isLunar: Bool = false,
        daysRemaining: Int,
        isPast: Bool,
        categoryName: String,
        colorHex: String,
        iconName: String,
        workingDays: Int?,
        isPinned: Bool
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.targetDateString = targetDateString
        self.targetDate = targetDate
        self.startDate = startDate
        self.repeatRuleRaw = repeatRuleRaw
        self.isElapsedAnniversary = isElapsedAnniversary
        self.includesToday = includesToday
        self.isLunar = isLunar
        self.daysRemaining = daysRemaining
        self.isPast = isPast
        self.categoryName = categoryName
        self.colorHex = colorHex
        self.iconName = iconName
        self.workingDays = workingDays
        self.isPinned = isPinned
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.title = try c.decode(String.self, forKey: .title)
        self.subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        self.targetDateString = try c.decodeIfPresent(String.self, forKey: .targetDateString) ?? ""
        self.daysRemaining = try c.decodeIfPresent(Int.self, forKey: .daysRemaining) ?? 0
        self.isPast = try c.decodeIfPresent(Bool.self, forKey: .isPast) ?? false
        self.targetDate = try c.decodeIfPresent(Date.self, forKey: .targetDate)
            ?? Calendar.current.date(byAdding: .day, value: self.daysRemaining, to: Calendar.current.startOfDay(for: Date()))
            ?? Date()
        self.startDate = try c.decodeIfPresent(Date.self, forKey: .startDate)
            ?? Calendar.current.date(byAdding: .day, value: -30, to: self.targetDate)
            ?? self.targetDate
        self.repeatRuleRaw = try c.decodeIfPresent(String.self, forKey: .repeatRuleRaw) ?? WidgetRepeatRule.none.rawValue
        self.isElapsedAnniversary = try c.decodeIfPresent(Bool.self, forKey: .isElapsedAnniversary) ?? (self.daysRemaining < 0)
        self.includesToday = try c.decodeIfPresent(Bool.self, forKey: .includesToday) ?? false
        self.isLunar = try c.decodeIfPresent(Bool.self, forKey: .isLunar) ?? false
        self.categoryName = try c.decodeIfPresent(String.self, forKey: .categoryName) ?? "自定义"
        self.colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#B85D3B"
        self.iconName = try c.decodeIfPresent(String.self, forKey: .iconName) ?? "hourglass"
        self.workingDays = try c.decodeIfPresent(Int.self, forKey: .workingDays)
        self.isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
    }

    // MARK: - 实时推算工具（跨午夜不打开主应用也可精准更新）
    public var repeatRule: WidgetRepeatRule {
        WidgetRepeatRule(rawValue: repeatRuleRaw) ?? .none
    }

    public func nextOccurrence(at referenceDate: Date) -> Date {
        WidgetCalendarMath.nextOccurrence(targetDate: targetDate, referenceDate: referenceDate, rule: repeatRule)
    }

    public func resolvedIsElapsedAnniversary(at referenceDate: Date) -> Bool {
        guard repeatRule == .none else { return false }
        let cal = Calendar(identifier: .gregorian)
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrence(at: referenceDate))
        let rawDiff = cal.dateComponents([.day], from: start, to: end).day ?? 0
        return rawDiff < 0 || (rawDiff == 0 && (categoryName == "纪念日" || includesToday))
    }

    public func resolvedDaysRemaining(at referenceDate: Date) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrence(at: referenceDate))
        let diff = cal.dateComponents([.day], from: start, to: end).day ?? 0
        if includesToday && diff > 0 {
            return diff + 1
        }
        return diff
    }

    public func resolvedElapsedDays(at referenceDate: Date) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let start = cal.startOfDay(for: referenceDate)
        let origin = cal.startOfDay(for: targetDate)
        let rawDiff = cal.dateComponents([.day], from: start, to: origin).day ?? 0
        guard rawDiff <= 0 else { return 0 }
        let past = abs(rawDiff)
        return includesToday ? (past + 1) : max(past, 1)
    }

    public func resolvedWorkingDays(
        at referenceDate: Date,
        offDayKeys: Set<String>,
        makeupDayKeys: Set<String>
    ) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrence(at: referenceDate))
        if start == end { return 0 }

        let isForward = end > start
        var cur = isForward ? start : end
        let limit = isForward ? end : start
        var workdays = 0

        while cur < limit {
            let key = WidgetCalendarMath.shortDateKey(for: cur)
            if makeupDayKeys.contains(key) {
                workdays += 1
            } else if offDayKeys.contains(key) {
                // 法定节假日放假
            } else if !cal.isDateInWeekend(cur) {
                workdays += 1
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = next
        }
        return isForward ? workdays : -workdays
    }

    public func resolvedMilestone(at referenceDate: Date) -> (title: String, daysLeft: Int, targetDays: Int, previousDays: Int)? {
        guard resolvedIsElapsedAnniversary(at: referenceDate) else { return nil }
        let currentDays = resolvedElapsedDays(at: referenceDate)
        let cal = Calendar(identifier: .gregorian)
        let origin = cal.startOfDay(for: targetDate)

        var candidates: [(title: String, targetDays: Int)] = [
            ("30 天", 30), ("50 天", 50), ("100 天", 100), ("200 天", 200),
            ("300 天", 300), ("500 天", 500), ("520 天", 520), ("666 天", 666),
            ("888 天", 888), ("1000 天", 1000), ("1314 天", 1314), ("1500 天", 1500),
            ("2000 天", 2000), ("3000 天", 3000), ("5000 天", 5000), ("10000 天", 10000)
        ]

        if currentDays > 2000 {
            let nextHundred = ((currentDays / 500) + 1) * 500
            if !candidates.contains(where: { $0.targetDays == nextHundred }) {
                candidates.append(("\(nextHundred) 天", nextHundred))
            }
        }

        for yr in 1...100 {
            if let annivDate = cal.date(byAdding: .year, value: yr, to: origin) {
                let rawDays = cal.dateComponents([.day], from: origin, to: annivDate).day ?? (yr * 365)
                let targetDays = includesToday ? (rawDays + 1) : rawDays
                candidates.append(("\(yr) 周年", targetDays))
                if targetDays > currentDays + 400 { break }
            }
        }

        candidates.sort { a, b in
            if a.targetDays == b.targetDays {
                return a.title.contains("周年")
            }
            return a.targetDays < b.targetDays
        }

        var unique: [(title: String, targetDays: Int)] = []
        for item in candidates {
            if unique.last?.targetDays != item.targetDays {
                unique.append(item)
            }
        }

        guard let nextIdx = unique.firstIndex(where: { $0.targetDays >= currentDays }) else { return nil }
        let nextItem = unique[nextIdx]
        let prevDays = nextIdx > 0 ? unique[nextIdx - 1].targetDays : 0
        return (nextItem.title, max(0, nextItem.targetDays - currentDays), nextItem.targetDays, prevDays)
    }

    public func resolvedMilestoneBadge(at referenceDate: Date) -> String? {
        guard let info = resolvedMilestone(at: referenceDate) else { return nil }
        if info.daysLeft == 0 {
            return "今天满 \(info.title)"
        }
        return "距 \(info.title) 还有 \(info.daysLeft) 天"
    }

    public func resolvedProgress(at referenceDate: Date) -> Double {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: referenceDate)
        let nextTarget = cal.startOfDay(for: nextOccurrence(at: referenceDate))

        if resolvedIsElapsedAnniversary(at: referenceDate) {
            if let info = resolvedMilestone(at: referenceDate) {
                if info.daysLeft == 0 { return 1.0 }
                let current = resolvedElapsedDays(at: referenceDate)
                let span = max(1, info.targetDays - info.previousDays)
                let progressed = max(0, current - info.previousDays)
                return min(max(Double(progressed) / Double(span), 0.08), 1.0)
            }
            return 1.0
        }

        var baseStart = cal.startOfDay(for: startDate)
        switch repeatRule {
        case .yearly, .lunarYearly:
            baseStart = cal.date(byAdding: .year, value: -1, to: nextTarget) ?? baseStart
        case .monthly:
            baseStart = cal.date(byAdding: .month, value: -1, to: nextTarget) ?? baseStart
        case .weekly:
            baseStart = cal.date(byAdding: .day, value: -7, to: nextTarget) ?? baseStart
        case .daily:
            baseStart = cal.date(byAdding: .day, value: -1, to: nextTarget) ?? baseStart
        case .none:
            break
        }

        let s = baseStart.timeIntervalSince1970
        let e = nextTarget.timeIntervalSince1970
        let now = today.timeIntervalSince1970
        if e <= s { return 1.0 }
        return min(max((now - s) / (e - s), 0.08), 1.0)
    }
}

// MARK: - 小组件共享待办数据结构
public struct WidgetTodoItem: Codable, Identifiable, Hashable {
    public let id: String
    public let title: String
    public let scheduledDate: Date
    public let hasDueDate: Bool
    public var dueDate: Date? { hasDueDate ? scheduledDate : nil }
    public let timeTag: String
    public var isCompleted: Bool
    public let priorityColorHex: String
    public let priorityRank: Int

    enum CodingKeys: String, CodingKey {
        case id, title, scheduledDate, hasDueDate, timeTag, isCompleted, priorityColorHex, priorityRank
    }

    public init(
        id: String,
        title: String,
        scheduledDate: Date,
        hasDueDate: Bool = true,
        timeTag: String,
        isCompleted: Bool,
        priorityColorHex: String,
        priorityRank: Int = 2
    ) {
        self.id = id
        self.title = title
        self.scheduledDate = scheduledDate
        self.hasDueDate = hasDueDate
        self.timeTag = timeTag
        self.isCompleted = isCompleted
        self.priorityColorHex = priorityColorHex
        self.priorityRank = priorityRank
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.title = try c.decode(String.self, forKey: .title)
        self.scheduledDate = try c.decode(Date.self, forKey: .scheduledDate)
        self.hasDueDate = try c.decodeIfPresent(Bool.self, forKey: .hasDueDate) ?? true
        self.timeTag = try c.decodeIfPresent(String.self, forKey: .timeTag) ?? ""
        self.isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        self.priorityColorHex = try c.decodeIfPresent(String.self, forKey: .priorityColorHex) ?? "#3D6373"
        self.priorityRank = try c.decodeIfPresent(Int.self, forKey: .priorityRank) ?? 2
    }
}

// MARK: - 小组件共享总载荷
public struct WidgetDataPayload: Codable {
    public let lastUpdated: Date
    public let todayDateString: String
    public let todayLunarString: String
    public let showWorkdaysOnly: Bool
    public let events: [WidgetEventItem]
    public var todos: [WidgetTodoItem]
    public let offDayKeys: [String]
    public let makeupDayKeys: [String]
    public let visualStyleRaw: String?

    enum CodingKeys: String, CodingKey {
        case lastUpdated, todayDateString, todayLunarString
        case showWorkdaysOnly, events, todos, offDayKeys, makeupDayKeys, visualStyleRaw
    }

    public init(
        lastUpdated: Date = Date(),
        todayDateString: String,
        todayLunarString: String,
        showWorkdaysOnly: Bool = true,
        events: [WidgetEventItem],
        todos: [WidgetTodoItem] = [],
        offDayKeys: [String] = [],
        makeupDayKeys: [String] = [],
        visualStyleRaw: String? = nil
    ) {
        self.lastUpdated = lastUpdated
        self.todayDateString = todayDateString
        self.todayLunarString = todayLunarString
        self.showWorkdaysOnly = showWorkdaysOnly
        self.events = events
        self.todos = todos
        self.offDayKeys = offDayKeys
        self.makeupDayKeys = makeupDayKeys
        self.visualStyleRaw = visualStyleRaw
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.lastUpdated = try c.decodeIfPresent(Date.self, forKey: .lastUpdated) ?? Date()
        self.todayDateString = try c.decodeIfPresent(String.self, forKey: .todayDateString) ?? ""
        self.todayLunarString = try c.decodeIfPresent(String.self, forKey: .todayLunarString) ?? ""
        self.showWorkdaysOnly = try c.decodeIfPresent(Bool.self, forKey: .showWorkdaysOnly) ?? true
        self.events = try c.decodeIfPresent([WidgetEventItem].self, forKey: .events) ?? []
        self.todos = try c.decodeIfPresent([WidgetTodoItem].self, forKey: .todos) ?? []
        self.offDayKeys = try c.decodeIfPresent([String].self, forKey: .offDayKeys) ?? []
        self.makeupDayKeys = try c.decodeIfPresent([String].self, forKey: .makeupDayKeys) ?? []
        self.visualStyleRaw = try c.decodeIfPresent(String.self, forKey: .visualStyleRaw)
    }
}

// MARK: - 轻量跨进程路径与公农历/节气/日期计算工具（供 Widget 跨午夜独立演算）
public enum WidgetCalendarMath {
    private static let chineseCalendar = Calendar(identifier: .chinese)
    private static let gregorianCalendar = Calendar(identifier: .gregorian)

    private static let lunarMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月"
    ]

    private static let lunarDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    private static let termConfigs: [(name: String, month: Int, c: Double)] = [
        ("小寒", 1, 5.4055), ("大寒", 1, 20.12),
        ("立春", 2, 3.87), ("雨水", 2, 18.73),
        ("惊蛰", 3, 5.63), ("春分", 3, 20.646),
        ("清明", 4, 4.81), ("谷雨", 4, 20.1),
        ("立夏", 5, 5.52), ("小满", 5, 21.04),
        ("芒种", 6, 5.678), ("夏至", 6, 21.37),
        ("小暑", 7, 7.108), ("大暑", 7, 22.83),
        ("立秋", 8, 7.5), ("处暑", 8, 23.13),
        ("白露", 9, 7.646), ("秋分", 9, 23.042),
        ("寒露", 10, 8.318), ("霜降", 10, 23.438),
        ("立冬", 11, 7.438), ("小雪", 11, 22.36),
        ("大雪", 12, 7.18), ("冬至", 12, 21.94)
    ]

    public static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    public static let monthDayWeekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEE"
        return f
    }()

    public static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    public static func shortDateKey(for date: Date) -> String {
        shortDateFormatter.string(from: date)
    }

    public static func shortLunarString(for date: Date) -> String {
        let comps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: date)
        guard let m = comps.month, let d = comps.day, m >= 1, m <= 12, d >= 1, d <= 30 else {
            return ""
        }
        if d == 1 {
            let prefix = (comps.isLeapMonth == true) ? "闰" : ""
            return prefix + lunarMonths[m - 1]
        }
        return lunarDays[d - 1]
    }

    public static func fullLunarMonthDay(for date: Date) -> String {
        let comps = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: date)
        guard let m = comps.month, let d = comps.day, m >= 1, m <= 12, d >= 1, d <= 30 else {
            return ""
        }
        let prefix = (comps.isLeapMonth == true) ? "闰" : ""
        return "\(prefix)\(lunarMonths[m - 1])\(lunarDays[d - 1])"
    }

    public static func solarTerm(for date: Date) -> String? {
        let year = gregorianCalendar.component(.year, from: date)
        let month = gregorianCalendar.component(.month, from: date)
        let day = gregorianCalendar.component(.day, from: date)
        guard year >= 2000 && year <= 2099 else { return nil }
        let y = Double(year % 100)
        for term in termConfigs where term.month == month {
            var calcDay = Int(floor(y * 0.2422 + term.c) - floor((y - 1) / 4))
            if year == 2019 && term.name == "小寒" { calcDay -= 1 }
            if year == 2084 && term.name == "春分" { calcDay += 1 }
            if day == calcDay { return term.name }
        }
        return nil
    }

    static func lunarYear(for date: Date) -> Int {
        let start = chineseCalendar.dateInterval(of: .year, for: date)?.start ?? date
        return gregorianCalendar.component(.year, from: start)
    }

    static func gregorianDate(lunarYear: Int, month: Int, day: Int, isLeap: Bool) -> Date? {
        let gregorian = gregorianCalendar
        let chinese = chineseCalendar
        guard let midyear = gregorian.date(from: DateComponents(year: lunarYear, month: 6, day: 1)) else { return nil }
        var components = chinese.dateComponents([.era, .year], from: midyear)
        components.month = month
        components.day = day
        components.isLeapMonth = isLeap
        guard let date = chinese.date(from: components) else { return nil }
        let actual = chinese.dateComponents([.era, .year, .month, .day, .isLeapMonth], from: date)
        guard actual.era == components.era, actual.year == components.year,
              actual.month == month, actual.day == day,
              (actual.isLeapMonth ?? false) == isLeap else { return nil }
        return date
    }

    static func nextOccurrence(targetDate: Date, referenceDate: Date, rule: WidgetRepeatRule) -> Date {
        let cal = gregorianCalendar
        let anchor = cal.startOfDay(for: targetDate)
        let today = cal.startOfDay(for: referenceDate)
        guard rule != .none, anchor < today else { return anchor }

        switch rule {
        case .none, .daily:
            return today
        case .weekly:
            let days = cal.dateComponents([.day], from: anchor, to: today).day ?? 0
            return cal.date(byAdding: .day, value: (7 - days % 7) % 7, to: today) ?? today
        case .monthly, .yearly:
            let unit: Calendar.Component = rule == .monthly ? .month : .year
            let anchorPeriod = cal.dateInterval(of: unit, for: anchor)?.start ?? anchor
            let currentPeriod = cal.dateInterval(of: unit, for: today)?.start ?? today
            let step = cal.dateComponents([unit], from: anchorPeriod, to: currentPeriod).value(for: unit) ?? 0
            let candidate = cal.date(byAdding: unit, value: step, to: anchor) ?? anchor
            return candidate >= today ? candidate : (cal.date(byAdding: unit, value: step + 1, to: anchor) ?? anchor)
        case .lunarYearly:
            return nextLunarOccurrence(targetDate: anchor, referenceDate: today)
        }
    }

    public static func nextLunarOccurrence(targetDate: Date, referenceDate: Date) -> Date {
        let today = gregorianCalendar.startOfDay(for: referenceDate)
        let anchor = gregorianCalendar.startOfDay(for: targetDate)
        guard anchor < today else { return anchor }
        let components = chineseCalendar.dateComponents([.month, .day, .isLeapMonth], from: anchor)
        guard let month = components.month, let day = components.day else { return anchor }
        let year = lunarYear(for: today)
        for candidateYear in year...(year + 1) {
            // 无对应闰月时用同月的非闰月，无三十时用该月廿九。
            let isLeap = components.isLeapMonth == true
                && gregorianDate(lunarYear: candidateYear, month: month, day: 1, isLeap: true) != nil
            let date = gregorianDate(lunarYear: candidateYear, month: month, day: day, isLeap: isLeap)
                ?? gregorianDate(lunarYear: candidateYear, month: month, day: min(29, day), isLeap: isLeap)
            if let date, date >= today { return date }
        }
        return anchor
    }

    // 统一共享存储路径（支持 App Group 优先 + Application Support 兜底）
    public static let appGroupIdentifier = "group.com.liyuteng.CountDown"

    public static func widgetDataURLs() -> [URL] {
        var urls: [URL] = []
        if let groupDir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            urls.append(groupDir.appendingPathComponent("widget_data.json"))
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        urls.append(appSupport.appendingPathComponent("CountDownWorkbench/widget_data.json"))
        urls.append(appSupport.appendingPathComponent("CountDown/widget_data.json"))
        return urls
    }
}

struct WidgetTodoChange: Codable {
    static let notificationName = Notification.Name("com.liyuteng.CountDown.widgetDidToggleTodo")

    let todoId: UUID
    let isCompleted: Bool
    let date: Date

    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CountDown/widget_todo_changes", isDirectory: true)
    }

    func save(in directory: URL = Self.directory) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(UUID().uuidString + ".json")
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    static func pending(in directory: URL = Self.directory) -> [(URL, Self)] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        return urls.compactMap { url -> (URL, Self)? in
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url),
                  let change = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
            return (url, change)
        }.sorted { $0.1.date < $1.1.date }
    }
}
