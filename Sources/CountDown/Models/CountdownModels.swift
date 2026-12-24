import Foundation
import SwiftUI

// MARK: - 倒数日分类枚举（扩展实用分类，简明统一）
enum EventCategory: String, Codable, CaseIterable, Identifiable {
    case all = "全部"
    case pinned = "置顶"
    case work = "工作"
    case anniversary = "纪念日"
    case solar = "节气"
    case holiday = "节日"
    case custom = "自定义"

    var id: String { rawValue }
}

// MARK: - 重复周期规则（支持公历与农历按年重复、天/周/月/年）
enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case none = "不重复"
    case daily = "每天重复"
    case weekly = "每周重复"
    case monthly = "每月重复"
    case yearly = "每年重复 (公历)"
    case lunarYearly = "每年重复 (农历)"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .none: return "不重复"
        case .daily: return "天"
        case .weekly: return "周"
        case .monthly: return "月"
        case .yearly, .lunarYearly: return "年"
        }
    }
}

// MARK: - 动态菜单栏标题呈现模式
enum MenuBarTitleStyle: String, Codable, CaseIterable, Identifiable {
    case smart = "智能模式 (专注显示倒计时 / 平时显示置顶)"
    case pinnedCountdown = "置顶倒数日"
    case todayLunar = "今日农历与节气"
    case todayDate = "公历日期与星期"
    case custom = "自定义模板 / 文案 (支持 {title} {days} {date} {lunar})"
    case iconOnly = "极简图标"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .smart: return "智能模式"
        case .pinnedCountdown: return "置顶倒数日"
        case .todayLunar: return "农历节气"
        case .todayDate: return "公历日期"
        case .custom: return "自定义显示"
        case .iconOnly: return "仅图标"
        }
    }

    var icon: String {
        switch self {
        case .smart: return "sparkles"
        case .pinnedCountdown: return "pin.fill"
        case .todayLunar: return "moon.stars.fill"
        case .todayDate: return "calendar"
        case .custom: return "slider.horizontal.3"
        case .iconOnly: return "app.badge"
        }
    }
}

// MARK: - 待办事项优先级
enum TodoPriority: String, Codable, CaseIterable, Identifiable {
    case high = "高优"
    case medium = "中优"
    case normal = "普通"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .high: return "高"
        case .medium: return "中"
        case .normal: return "普"
        }
    }

    var sortRank: Int {
        switch self {
        case .high: return 0
        case .medium: return 1
        case .normal: return 2
        }
    }

    var colorHex: String {
        switch self {
        case .high: return "#B85D3B"
        case .medium: return "#C68B3E"
        case .normal: return "#3D6373"
        }
    }
}

// MARK: - 倒数日 / 纪念日核心模型
struct CountdownEvent: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var subtitle: String
    var targetDate: Date
    var startDate: Date
    var category: EventCategory
    var repeatRule: RepeatRule
    var icon: String
    var colorHex: String
    var isPinned: Bool = false
    var includesToday: Bool = false
    var isLunar: Bool = false

    // 自定义提醒与通知配置
    var reminderEnabled: Bool = false
    var advanceReminderDays: [Int] = [0, 1] // 0=当天, 1=提前1天, 3=提前3天等
    var reminderTimeHour: Int = 9           // 提醒小时（默认上午 9 点）
    var reminderTimeMinute: Int = 0         // 提醒分钟
    var milestoneReminderEnabled: Bool = true // 纪念日专属：满百天/周年当天提醒
    var milestoneAdvanceReminderDays: [Int] = [3] // 纪念日专属：提前 N 天准备礼物/惊喜
    var customNotes: String = ""            // 自定义专属备注与心语

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, targetDate, startDate, category, repeatRule
        case icon, colorHex, isPinned, includesToday, isLunar
        case reminderEnabled, advanceReminderDays, reminderTimeHour, reminderTimeMinute
        case milestoneReminderEnabled, milestoneAdvanceReminderDays, customNotes
    }

    init(
        id: UUID = UUID(),
        title: String,
        subtitle: String,
        targetDate: Date,
        startDate: Date,
        category: EventCategory,
        repeatRule: RepeatRule,
        icon: String,
        colorHex: String,
        isPinned: Bool = false,
        includesToday: Bool = false,
        isLunar: Bool = false,
        reminderEnabled: Bool = false,
        advanceReminderDays: [Int] = [0, 1],
        reminderTimeHour: Int = 9,
        reminderTimeMinute: Int = 0,
        milestoneReminderEnabled: Bool = true,
        milestoneAdvanceReminderDays: [Int] = [3],
        customNotes: String = ""
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.targetDate = targetDate
        self.startDate = startDate
        self.category = category
        self.repeatRule = repeatRule
        self.icon = icon
        self.colorHex = colorHex
        self.isPinned = isPinned
        self.includesToday = includesToday
        self.isLunar = isLunar
        self.reminderEnabled = reminderEnabled
        self.advanceReminderDays = advanceReminderDays
        self.reminderTimeHour = reminderTimeHour
        self.reminderTimeMinute = reminderTimeMinute
        self.milestoneReminderEnabled = milestoneReminderEnabled
        self.milestoneAdvanceReminderDays = milestoneAdvanceReminderDays
        self.customNotes = customNotes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = try container.decode(String.self, forKey: .title)
        self.subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        self.targetDate = try container.decode(Date.self, forKey: .targetDate)
        self.startDate = try container.decodeIfPresent(Date.self, forKey: .startDate) ?? self.targetDate
        self.category = try container.decodeIfPresent(EventCategory.self, forKey: .category) ?? .custom
        self.repeatRule = try container.decodeIfPresent(RepeatRule.self, forKey: .repeatRule) ?? .none
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? "heart.fill"
        self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#B85D3B"
        self.isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        self.includesToday = try container.decodeIfPresent(Bool.self, forKey: .includesToday) ?? false
        self.isLunar = try container.decodeIfPresent(Bool.self, forKey: .isLunar) ?? false
        self.reminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? false
        self.advanceReminderDays = try container.decodeIfPresent([Int].self, forKey: .advanceReminderDays) ?? [0, 1]
        self.reminderTimeHour = try container.decodeIfPresent(Int.self, forKey: .reminderTimeHour) ?? 9
        self.reminderTimeMinute = try container.decodeIfPresent(Int.self, forKey: .reminderTimeMinute) ?? 0
        self.milestoneReminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .milestoneReminderEnabled) ?? true
        self.milestoneAdvanceReminderDays = try container.decodeIfPresent([Int].self, forKey: .milestoneAdvanceReminderDays) ?? [3]
        self.customNotes = try container.decodeIfPresent(String.self, forKey: .customNotes) ?? ""
    }

    func usesMilestoneReminders(from referenceDate: Date) -> Bool {
        repeatRule == .none
            && Calendar.current.compare(targetDate, to: referenceDate, toGranularity: .day) == .orderedAscending
    }

    func nextStandardReminder(daysBefore: Int, after referenceDate: Date) -> Date? {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: referenceDate)
        guard daysBefore >= 0,
              let reminderToday = cal.date(bySettingHour: reminderTimeHour, minute: reminderTimeMinute, second: 0, of: today),
              let firstReminderDay = cal.date(byAdding: .day, value: reminderToday > referenceDate ? 0 : 1, to: today),
              let firstTarget = cal.date(byAdding: .day, value: daysBefore, to: firstReminderDay) else { return nil }
        let occurrence = nextOccurrenceDate(from: firstTarget)
        guard occurrence >= firstTarget,
              let day = cal.date(byAdding: .day, value: -daysBefore, to: occurrence),
              let reminder = cal.date(bySettingHour: reminderTimeHour, minute: reminderTimeMinute, second: 0, of: day),
              reminder > referenceDate else { return nil }
        return reminder
    }

    // 获取下一次即将触发的提醒文案（用于详情卡片中的展示）
    func nextUpcomingReminderDescription(from referenceDate: Date = Date()) -> String? {
        guard reminderEnabled else { return nil }
        let cal = Calendar.current
        let now = referenceDate

        if usesMilestoneReminders(from: referenceDate) {
            let milestones = allAnniversaryMilestones(from: referenceDate)
            for m in milestones where !m.isCompleted {
                var candidates: [(date: Date, text: String)] = []
                for adv in milestoneAdvanceReminderDays where adv > 0 {
                    if let d = cal.date(byAdding: .day, value: -adv, to: m.targetDate) {
                        var comps = cal.dateComponents([.year, .month, .day], from: d)
                        comps.hour = reminderTimeHour
                        comps.minute = reminderTimeMinute
                        if let t = cal.date(from: comps), t > now {
                            candidates.append((date: t, text: "\(LunarCalendarHelper.shortMonthDayFormatter.string(from: t)) 提前 \(adv) 天准备【\(m.title)】"))
                        }
                    }
                }
                if milestoneReminderEnabled {
                    var comps = cal.dateComponents([.year, .month, .day], from: m.targetDate)
                    comps.hour = reminderTimeHour
                    comps.minute = reminderTimeMinute
                    if let t = cal.date(from: comps), t > now {
                        candidates.append((date: t, text: "\(LunarCalendarHelper.shortMonthDayFormatter.string(from: t)) 达成【\(m.title)】当天"))
                    }
                }
                candidates.sort { $0.date < $1.date }
                if let first = candidates.first {
                    return first.text
                }
            }
            return nil
        } else {
            var candidates: [(date: Date, text: String)] = []
            for adv in advanceReminderDays {
                if let date = nextStandardReminder(daysBefore: adv, after: now) {
                    let desc = adv == 0 ? "目标日当天" : "提前 \(adv) 天"
                    candidates.append((date: date, text: "\(LunarCalendarHelper.shortMonthDayFormatter.string(from: date)) \(desc)"))
                }
            }
            candidates.sort { $0.date < $1.date }
            return candidates.first?.text
        }
    }

    // 计算距离指定基准日（今天）的自然日天数（正数=未来还有X天，负数=过去已过X天）
    func daysDifference(from referenceDate: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrenceDate(from: referenceDate))
        let diff = cal.dateComponents([.day], from: start, to: end).day ?? 0
        if includesToday && diff > 0 {
            return diff + 1
        }
        return diff
    }

    // 计算有效工作日天数（精准支持中国法定节假日与调休补班）
    @MainActor
    func workingDaysDifference(from referenceDate: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrenceDate(from: referenceDate))
        if start == end { return 0 }

        let isForward = end > start
        var cur = isForward ? start : end
        let limit = isForward ? end : start
        var workdays = 0

        let holidayService = ChinaHolidayService.shared

        while cur < limit {
            if holidayService.isMakeupWorkday(for: cur) {
                // 国务院调休补班日，计入工作日
                workdays += 1
            } else if holidayService.isOffDay(for: cur) {
                // 法定节假日放假，不计入工作日
            } else if !cal.isDateInWeekend(cur) {
                // 正常工作日（周一至周五）
                workdays += 1
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = next
        }
        return isForward ? workdays : -workdays
    }

    // 处理周期重复后的下一个目标日期（含农历与公历计算）
    func nextOccurrenceDate(from referenceDate: Date = Date()) -> Date {
        WidgetCalendarMath.nextOccurrence(
            targetDate: targetDate,
            referenceDate: referenceDate,
            rule: WidgetRepeatRule(rawValue: repeatRule.rawValue) ?? .none
        )
    }

    // 判断是否处于正数累计模式（过去日期，或分类为纪念日且目标日为今天及以前）
    func isElapsedAnniversary(from referenceDate: Date = Date()) -> Bool {
        guard repeatRule == .none else { return false }
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: nextOccurrenceDate(from: referenceDate))
        let rawDiff = cal.dateComponents([.day], from: start, to: end).day ?? 0
        return rawDiff < 0 || (rawDiff == 0 && (category == .anniversary || includesToday))
    }

    // 计算正数累计天数（若勾选包含当天/起始日为第1天，则 +1）
    func elapsedAnniversaryDays(from referenceDate: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: targetDate)
        let rawDiff = cal.dateComponents([.day], from: start, to: end).day ?? 0
        guard rawDiff <= 0 else { return 0 }
        let past = abs(rawDiff)
        return includesToday ? (past + 1) : max(past, 1)
    }

    // 纪念日里程碑与周年节点结构
    struct AnniversaryMilestoneInfo: Equatable {
        let title: String            // 如 "100 天"、"520 天"、"1 周年"
        let daysLeft: Int            // 距离该节点剩余天数 (0 表示今天正好达成)
        let targetDaysCount: Int     // 节点对应的累计天数
        let previousDaysCount: Int   // 上一个节点对应的累计天数
    }

    // 纪念日全览时光轴记录结构
    struct AnniversaryMilestoneRecord: Identifiable, Equatable {
        var id: String { "\(title)-\(targetDays)" }
        let title: String
        let targetDate: Date
        let targetDays: Int
        let daysLeft: Int
        let isCompleted: Bool
        let isCurrentTarget: Bool
    }

    // 多维时光量化统计结构
    struct AnniversaryTimeBreakdown: Equatable {
        let totalDays: Int
        let weeks: Int
        let remainingDaysInWeek: Int
        let years: Int
        let months: Int
        let remainingDaysInMonth: Int
        let workdays: Int
        let weekendsAndHolidays: Int
        let totalHours: Int
        let totalMinutes: Int
        let estimatedHeartbeatsMillions: Double
    }

    // 计算多维时光分解指标
    @MainActor
    func anniversaryTimeBreakdown(from referenceDate: Date = Date()) -> AnniversaryTimeBreakdown {
        let currentDays = elapsedAnniversaryDays(from: referenceDate)
        let cal = Calendar.current
        let origin = cal.startOfDay(for: targetDate)
        let today = cal.startOfDay(for: referenceDate)

        let weeks = currentDays / 7
        let remDaysWeek = currentDays % 7

        let dateComps = cal.dateComponents([.year, .month, .day], from: origin, to: today)
        let yrs = max(0, dateComps.year ?? 0)
        let mos = max(0, dateComps.month ?? 0)
        let remDaysMonth = max(0, dateComps.day ?? 0)

        let wDays = abs(workingDaysDifference(from: referenceDate))
        let restDays = max(0, currentDays - wDays)

        let hours = currentDays * 24
        let mins = hours * 60
        let heartbeats = Double(mins * 72) / 1_000_000.0

        return AnniversaryTimeBreakdown(
            totalDays: currentDays,
            weeks: weeks,
            remainingDaysInWeek: remDaysWeek,
            years: yrs,
            months: mos,
            remainingDaysInMonth: remDaysMonth,
            workdays: wDays,
            weekendsAndHolidays: restDays,
            totalHours: hours,
            totalMinutes: mins,
            estimatedHeartbeatsMillions: heartbeats
        )
    }

    // 获取完整纪念日时光轴序列（已达成精选 + 当前目标 + 未来期待）
    func allAnniversaryMilestones(from referenceDate: Date = Date()) -> [AnniversaryMilestoneRecord] {
        guard isElapsedAnniversary(from: referenceDate) else { return [] }
        let currentDays = elapsedAnniversaryDays(from: referenceDate)
        let cal = Calendar.current
        let origin = cal.startOfDay(for: targetDate)

        var list: [(title: String, targetDays: Int, date: Date)] = []
        let dayCheckpoints = [30, 50, 100, 200, 300, 500, 520, 600, 666, 888, 1000, 1314, 1500, 2000, 3000, 5000, 10000]
        for d in dayCheckpoints {
            let offset = includesToday ? (d - 1) : d
            if let date = cal.date(byAdding: .day, value: offset, to: origin) {
                list.append((title: "\(d) 天", targetDays: d, date: date))
            }
        }

        for yr in 1...50 {
            if let annivDate = cal.date(byAdding: .year, value: yr, to: origin) {
                let rawDays = cal.dateComponents([.day], from: origin, to: annivDate).day ?? (yr * 365)
                let targetDays = includesToday ? (rawDays + 1) : rawDays
                list.append((title: "\(yr) 周年", targetDays: targetDays, date: annivDate))
            }
        }

        list.sort { a, b in
            if a.targetDays == b.targetDays {
                return a.title.contains("周年")
            }
            return a.targetDays < b.targetDays
        }

        var unique: [(title: String, targetDays: Int, date: Date)] = []
        for item in list {
            if unique.last?.targetDays != item.targetDays {
                unique.append(item)
            }
        }

        let firstUnreachedIdx = unique.firstIndex(where: { $0.targetDays >= currentDays }) ?? unique.count

        // 截取：已达成最多3个 + 当前进行中1个 + 未来最多5个
        let startIndex = max(0, firstUnreachedIdx - 3)
        let endIndex = min(unique.count, firstUnreachedIdx + 6)
        let slice = unique[startIndex..<endIndex]

        let currentTargetDays = (firstUnreachedIdx < unique.count) ? unique[firstUnreachedIdx].targetDays : -1

        return slice.map { item in
            let daysLeft = item.targetDays - currentDays
            let isCompleted = daysLeft < 0
            let isCurrentTarget = (item.targetDays == currentTargetDays)
            return AnniversaryMilestoneRecord(
                title: item.title,
                targetDate: item.date,
                targetDays: item.targetDays,
                daysLeft: max(0, daysLeft),
                isCompleted: isCompleted,
                isCurrentTarget: isCurrentTarget
            )
        }
    }

    // 星座推算
    static func constellation(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.month, .day], from: date)
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        switch (m, d) {
        case (1, 20...31), (2, 1...18): return "水瓶座 ♒️"
        case (2, 19...29), (3, 1...20): return "双鱼座 ♓️"
        case (3, 21...31), (4, 1...19): return "白羊座 ♈️"
        case (4, 20...30), (5, 1...20): return "金牛座 ♉️"
        case (5, 21...31), (6, 1...21): return "双子座 ♊️"
        case (6, 22...30), (7, 1...22): return "巨蟹座 ♋️"
        case (7, 23...31), (8, 1...22): return "狮子座 ♌️"
        case (8, 23...31), (9, 1...22): return "处女座 ♍️"
        case (9, 23...30), (10, 1...23): return "天秤座 ♎️"
        case (10, 24...31), (11, 1...22): return "天蝎座 ♏️"
        case (11, 23...30), (12, 1...21): return "射手座 ♐️"
        default: return "摩羯座 ♑️"
        }
    }

    // 智能捕捉下一个即将到来的纪念日节点（融合整百/特殊天数 + 整周年纪念）
    func nextAnniversaryMilestone(from referenceDate: Date = Date()) -> AnniversaryMilestoneInfo? {
        guard isElapsedAnniversary(from: referenceDate) else { return nil }
        let currentDays = elapsedAnniversaryDays(from: referenceDate)
        let cal = Calendar.current
        let origin = cal.startOfDay(for: targetDate)

        // 1. 经典纪念天数序列
        var candidates: [(title: String, targetDays: Int)] = [
            (title: "30 天", targetDays: 30),
            (title: "50 天", targetDays: 50),
            (title: "100 天", targetDays: 100),
            (title: "200 天", targetDays: 200),
            (title: "300 天", targetDays: 300),
            (title: "500 天", targetDays: 500),
            (title: "520 天", targetDays: 520),
            (title: "666 天", targetDays: 666),
            (title: "888 天", targetDays: 888),
            (title: "1000 天", targetDays: 1000),
            (title: "1314 天", targetDays: 1314),
            (title: "1500 天", targetDays: 1500),
            (title: "2000 天", targetDays: 2000),
            (title: "3000 天", targetDays: 3000),
            (title: "5000 天", targetDays: 5000),
            (title: "10000 天", targetDays: 10000)
        ]

        if currentDays > 2000 {
            let nextHundred = ((currentDays / 500) + 1) * 500
            if !candidates.contains(where: { $0.targetDays == nextHundred }) {
                candidates.append((title: "\(nextHundred) 天", targetDays: nextHundred))
            }
        }

        // 2. 融合整周年纪念日 (1周年 ~ 100周年)
        for yr in 1...100 {
            if let annivDate = cal.date(byAdding: .year, value: yr, to: origin) {
                let rawDays = cal.dateComponents([.day], from: origin, to: annivDate).day ?? (yr * 365)
                let targetDays = includesToday ? (rawDays + 1) : rawDays
                candidates.append((title: "\(yr) 周年", targetDays: targetDays))
                if targetDays > currentDays + 400 {
                    break
                }
            }
        }

        // 按累计天数排序（若天数相同，优先保留“周年”称号）
        candidates.sort { a, b in
            if a.targetDays == b.targetDays {
                return a.title.contains("周年")
            }
            return a.targetDays < b.targetDays
        }

        // 去重相同天数的节点
        var uniqueCandidates: [(title: String, targetDays: Int)] = []
        for item in candidates {
            if uniqueCandidates.last?.targetDays != item.targetDays {
                uniqueCandidates.append(item)
            }
        }

        guard let nextIdx = uniqueCandidates.firstIndex(where: { $0.targetDays >= currentDays }) else {
            return nil
        }

        let nextItem = uniqueCandidates[nextIdx]
        let prevDays = nextIdx > 0 ? uniqueCandidates[nextIdx - 1].targetDays : 0
        let daysLeft = max(0, nextItem.targetDays - currentDays)

        return AnniversaryMilestoneInfo(
            title: nextItem.title,
            daysLeft: daysLeft,
            targetDaysCount: nextItem.targetDays,
            previousDaysCount: prevDays
        )
    }

    // 纪念日下个节点精简提醒文案（用于卡片右下角与预览）
    func milestoneBadgeText(from referenceDate: Date = Date()) -> String? {
        guard let info = nextAnniversaryMilestone(from: referenceDate) else { return nil }
        if info.daysLeft == 0 {
            return "今天满 \(info.title)！"
        } else {
            return "距 \(info.title) 还有 \(info.daysLeft) 天"
        }
    }

    // 计算进度百分比 (0.08 ~ 1.0)
    func progress(at referenceDate: Date = Date()) -> Double {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        let nextTarget = cal.startOfDay(for: nextOccurrenceDate(from: referenceDate))

        // 如果是正数纪念日（已过去或起始日），按迈向下一个里程碑的进度计算
        if isElapsedAnniversary(from: referenceDate) {
            if let info = nextAnniversaryMilestone(from: referenceDate) {
                if info.daysLeft == 0 { return 1.0 }
                let current = elapsedAnniversaryDays(from: referenceDate)
                let span = max(1, info.targetDaysCount - info.previousDaysCount)
                let progressed = max(0, current - info.previousDaysCount)
                let ratio = Double(progressed) / Double(span)
                return min(max(ratio, 0.08), 1.0)
            }
            return 1.0
        }

        // 如果是重复事件，按周期起点计算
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
        let ratio = (now - s) / (e - s)
        return min(max(ratio, 0.08), 1.0)
    }

    // 兼容旧接口
    func upcomingMilestone(from referenceDate: Date = Date()) -> (milestone: Int, daysLeft: Int)? {
        guard let info = nextAnniversaryMilestone(from: referenceDate) else { return nil }
        return (info.targetDaysCount, info.daysLeft)
    }

    // 动态副标题展示（纪念日清晰展示起始日期，未来倒数日展示目标日期）
    func displaySubtitle(from referenceDate: Date = Date()) -> String {
        if isElapsedAnniversary(from: referenceDate) {
            if isLunar {
                let y = Calendar.current.component(.year, from: targetDate)
                return "始于 \(String(y))年 农历\(LunarCalendarHelper.fullLunarMonthDay(for: targetDate))"
            } else {
                let df = LunarCalendarHelper.shortDateFormatter
                return "始于 \(df.string(from: targetDate))"
            }
        }
        return subtitle
    }

    var swiftUIColor: Color {
        Color(hex: colorHex)
    }
}

// MARK: - 待办事项模型 (To-Do)
struct TodoItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var scheduledDate: Date
    // 旧文件缺少此字段，仍按原有计划日期展示。
    var hasDueDate: Bool?
    var dueDate: Date? { hasDueDate == false ? nil : scheduledDate }
    var timeTag: String
    var isCompleted: Bool = false
    var priority: TodoPriority = .normal
    var priorityColorHex: String = "#3D6373"
    var notes: String = ""
    var hasSpecificTime: Bool = false
    var reminderTimeHour: Int = 9
    var reminderTimeMinute: Int = 0
    var reminderEnabled: Bool = false
    var completedPomodoros: Int = 0
    var createdAt: Date = Date()
    var completedAt: Date? = nil
    var updatedAt: Date = Date()

    enum CodingKeys: String, CodingKey {
        case id, title, scheduledDate, hasDueDate, timeTag, isCompleted, priority, priorityColorHex
        case notes, hasSpecificTime, reminderTimeHour, reminderTimeMinute, reminderEnabled
        case completedPomodoros, createdAt, completedAt, updatedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        scheduledDate: Date,
        hasDueDate: Bool = true,
        timeTag: String = "",
        isCompleted: Bool = false,
        priority: TodoPriority = .normal,
        priorityColorHex: String? = nil,
        notes: String = "",
        hasSpecificTime: Bool = false,
        reminderTimeHour: Int = 9,
        reminderTimeMinute: Int = 0,
        reminderEnabled: Bool = false,
        completedPomodoros: Int = 0,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.scheduledDate = scheduledDate
        self.hasDueDate = hasDueDate
        self.priority = priority
        self.priorityColorHex = priorityColorHex ?? priority.colorHex
        self.isCompleted = isCompleted
        self.notes = notes
        self.hasSpecificTime = hasSpecificTime
        self.reminderTimeHour = reminderTimeHour
        self.reminderTimeMinute = reminderTimeMinute
        self.reminderEnabled = reminderEnabled
        self.completedPomodoros = completedPomodoros
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.updatedAt = updatedAt ?? completedAt ?? createdAt
        if timeTag.isEmpty {
            self.timeTag = Self.buildStaticTimeTag(
                date: scheduledDate,
                priority: priority,
                hasSpecificTime: hasSpecificTime,
                hour: reminderTimeHour,
                minute: reminderTimeMinute
            )
        } else {
            self.timeTag = timeTag
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = try c.decode(String.self, forKey: .title)
        self.scheduledDate = try c.decode(Date.self, forKey: .scheduledDate)
        self.hasDueDate = try c.decodeIfPresent(Bool.self, forKey: .hasDueDate)
        self.timeTag = try c.decodeIfPresent(String.self, forKey: .timeTag) ?? ""
        self.isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        let decodedPriority = try c.decodeIfPresent(TodoPriority.self, forKey: .priority) ?? .normal
        self.priority = decodedPriority
        self.priorityColorHex = try c.decodeIfPresent(String.self, forKey: .priorityColorHex) ?? decodedPriority.colorHex
        self.notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        self.hasSpecificTime = try c.decodeIfPresent(Bool.self, forKey: .hasSpecificTime) ?? false
        self.reminderTimeHour = try c.decodeIfPresent(Int.self, forKey: .reminderTimeHour) ?? 9
        self.reminderTimeMinute = try c.decodeIfPresent(Int.self, forKey: .reminderTimeMinute) ?? 0
        self.reminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? false
        self.completedPomodoros = try c.decodeIfPresent(Int.self, forKey: .completedPomodoros) ?? 0
        self.createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? self.scheduledDate
        self.completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        self.updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.completedAt ?? self.createdAt
    }

    static func buildStaticTimeTag(
        date: Date,
        priority: TodoPriority,
        hasSpecificTime: Bool,
        hour: Int,
        minute: Int
    ) -> String {
        let dateText = LunarCalendarHelper.shortMonthDayFormatter.string(from: date)
        if hasSpecificTime {
            let timeStr = String(format: "%02d:%02d", hour, minute)
            return "\(dateText) \(timeStr) · \(priority.rawValue)"
        }
        return "\(dateText) · \(priority.rawValue)"
    }

    var formattedTimeString: String {
        String(format: "%02d:%02d", reminderTimeHour, reminderTimeMinute)
    }

    func isOverdue(relativeTo referenceDate: Date = Date()) -> Bool {
        guard !isCompleted, dueDate != nil else { return false }
        let cal = Calendar.current
        return cal.startOfDay(for: scheduledDate) < cal.startOfDay(for: referenceDate)
    }

    func overdueDays(relativeTo referenceDate: Date = Date()) -> Int {
        guard dueDate != nil else { return 0 }
        let cal = Calendar.current
        let s = cal.startOfDay(for: scheduledDate)
        let r = cal.startOfDay(for: referenceDate)
        return max(0, cal.dateComponents([.day], from: s, to: r).day ?? 0)
    }

    func dynamicDateLabel(relativeTo referenceDate: Date = Date()) -> String {
        guard dueDate != nil else { return "无截止日期" }
        let cal = Calendar.current
        let targetDay = cal.startOfDay(for: scheduledDate)
        let today = cal.startOfDay(for: referenceDate)
        let diff = cal.dateComponents([.day], from: today, to: targetDay).day ?? 0

        let dayPart: String
        switch diff {
        case 0:
            dayPart = "今天"
        case 1:
            dayPart = "明天"
        case 2:
            dayPart = "后天"
        case -1:
            dayPart = "昨天"
        default:
            dayPart = LunarCalendarHelper.shortMonthDayFormatter.string(from: scheduledDate)
        }

        if hasSpecificTime {
            return "\(dayPart) \(formattedTimeString)"
        }
        return dayPart
    }
}

// MARK: - 日历单元格展示结构（使用基于日期的稳定 ID，消除每秒销毁重建）
struct CalendarDayItem: Identifiable, Equatable {
    let id: String // yyyy-MM-dd
    let date: Date
    let dayNumber: Int
    let isCurrentMonth: Bool
    let isToday: Bool
    let isWeekend: Bool
    let lunarText: String
    let solarTerm: String?
    let festival: String?
    let holidayBadge: LunarCalendarHelper.StatutoryHolidayBadge?
    let eventColors: [String]
    let hasUnfinishedTodo: Bool
    let allTodosCompleted: Bool
}

struct CalendarWeekRow: Identifiable, Equatable {
    let id: String // yyyy-Www
    let weekOfYear: Int
    let days: [CalendarDayItem]
}

// MARK: - Hex 颜色扩展
extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (37, 99, 235)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
