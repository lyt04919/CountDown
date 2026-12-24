import EventKit
import Foundation

// MARK: - 日程列表显示范围模式
enum ScheduleScopeMode: String, CaseIterable, Identifiable {
    case upcoming14Days = "近 14 天"
    case selectedDay = "选中日期"

    var id: String { rawValue }
}

// MARK: - 日程重复周期
enum CalendarScheduleRecurrence: String, CaseIterable, Identifiable, Hashable {
    case none = "不重复"
    case daily = "每天"
    case weekly = "每周"
    case monthly = "每月"
    case yearly = "每年"

    var id: String { rawValue }
}

// MARK: - 日程提醒时间预设
enum CalendarScheduleAlarmOption: Int, CaseIterable, Identifiable, Hashable {
    case none = -1
    case atTime = 0
    case fiveMinutes = 300
    case fifteenMinutes = 900
    case thirtyMinutes = 1800
    case oneHour = 3600
    case oneDay = 86400

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none: return "无提醒"
        case .atTime: return "日程开始时"
        case .fiveMinutes: return "提前 5 分钟"
        case .fifteenMinutes: return "提前 15 分钟"
        case .thirtyMinutes: return "提前 30 分钟"
        case .oneHour: return "提前 1 小时"
        case .oneDay: return "提前 1 天"
        }
    }
}

// MARK: - 系统日历日程条目（与 EventKit EKEvent 双向绑定）
struct CalendarScheduleItem: Identifiable, Hashable {
    let id: String
    let eventIdentifier: String
    let calendarIdentifier: String
    let calendarTitle: String
    let calendarColorHex: String
    let isEditable: Bool
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let location: String
    let notes: String
    let isRecurring: Bool
    let recurrence: CalendarScheduleRecurrence
    let alarmOption: CalendarScheduleAlarmOption

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "HH:mm"
        return df
    }()

    private static let monthDayTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 HH:mm"
        return df
    }()

    func timeRangeText(on referenceDay: Date) -> String {
        if isAllDay {
            return "全天"
        }
        let cal = Calendar.current
        let effectiveEnd = endDate > startDate ? endDate.addingTimeInterval(-1) : endDate
        if cal.isDate(startDate, inSameDayAs: referenceDay) && cal.isDate(effectiveEnd, inSameDayAs: referenceDay) {
            return "\(Self.timeFormatter.string(from: startDate)) – \(Self.timeFormatter.string(from: endDate))"
        }
        return "\(Self.monthDayTimeFormatter.string(from: startDate)) – \(Self.monthDayTimeFormatter.string(from: endDate))"
    }

    func subtitleLine(on referenceDay: Date) -> String {
        let timeStr = timeRangeText(on: referenceDay)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCalendar = calendarTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let extra: String
        if !trimmedLocation.isEmpty {
            extra = trimmedLocation
        } else if !trimmedCalendar.isEmpty {
            extra = trimmedCalendar
        } else if let firstLine = notes
            .components(separatedBy: .newlines)
            .map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            .first(where: { !$0.isEmpty }) {
            extra = firstLine
        } else {
            extra = ""
        }
        return extra.isEmpty ? timeStr : "\(timeStr) · \(extra)"
    }
}

// MARK: - 日程新建/编辑草稿
struct CalendarScheduleDraft: Identifiable, Equatable {
    let id: UUID
    let existingItem: CalendarScheduleItem?
    var title: String
    var startDate: Date
    var endDate: Date
    var isAllDay: Bool
    var calendarIdentifier: String
    var location: String
    var notes: String
    var recurrence: CalendarScheduleRecurrence
    var alarmOption: CalendarScheduleAlarmOption
    var replacesRecurrence = false
    var replacesAlarms = false

    static func newDraft(for date: Date, defaultCalendarId: String) -> CalendarScheduleDraft {
        let cal = Calendar.current
        let now = Date()
        let start: Date
        if cal.isDate(date, inSameDayAs: now) {
            let nextHour = (cal.component(.hour, from: now) + 1) % 24
            var comps = cal.dateComponents([.year, .month, .day], from: date)
            comps.hour = nextHour
            comps.minute = 0
            comps.second = 0
            let candidate = cal.date(from: comps) ?? date
            if nextHour == 0 {
                start = cal.date(byAdding: .day, value: 1, to: candidate) ?? candidate
            } else {
                start = candidate
            }
        } else {
            var comps = cal.dateComponents([.year, .month, .day], from: date)
            comps.hour = 9
            comps.minute = 0
            comps.second = 0
            start = cal.date(from: comps) ?? date
        }
        let end = cal.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)

        return CalendarScheduleDraft(
            id: UUID(),
            existingItem: nil,
            title: "",
            startDate: start,
            endDate: end,
            isAllDay: false,
            calendarIdentifier: defaultCalendarId,
            location: "",
            notes: "",
            recurrence: .none,
            alarmOption: .fifteenMinutes
        )
    }

    static func fromItem(_ item: CalendarScheduleItem) -> CalendarScheduleDraft {
        CalendarScheduleDraft(
            id: UUID(),
            existingItem: item,
            title: item.title,
            startDate: item.startDate,
            endDate: item.endDate,
            isAllDay: item.isAllDay,
            calendarIdentifier: item.calendarIdentifier,
            location: item.location,
            notes: item.notes,
            recurrence: item.recurrence,
            alarmOption: item.alarmOption
        )
    }

    func apply(to event: EKEvent, calendar: EKCalendar) {
        let original = existingItem
        if original?.calendarIdentifier != calendar.calendarIdentifier {
            event.calendar = calendar
        }
        if original?.title != title {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            event.title = trimmed.isEmpty ? "新建日程" : trimmed
        }
        if original?.isAllDay != isAllDay || original?.startDate != startDate || original?.endDate != endDate {
            event.isAllDay = isAllDay
            if isAllDay {
                let cal = Calendar.current
                let startDay = cal.startOfDay(for: startDate)
                event.startDate = startDay
                event.endDate = max(startDay, cal.startOfDay(for: endDate))
            } else {
                event.startDate = startDate
                event.endDate = max(endDate, startDate.addingTimeInterval(300))
            }
        }
        if original?.location != location {
            let trimmed = location.trimmingCharacters(in: .whitespacesAndNewlines)
            event.location = trimmed.isEmpty ? nil : trimmed
        }
        if original?.notes != notes {
            let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            event.notes = trimmed.isEmpty ? nil : trimmed
        }

        // 编辑表单只展示简化预设，保留用户没有选择替换的原始 EventKit 值。
        if replacesRecurrence || original?.recurrence != recurrence {
            let frequency: EKRecurrenceFrequency?
            switch recurrence {
            case .none: frequency = nil
            case .daily: frequency = .daily
            case .weekly: frequency = .weekly
            case .monthly: frequency = .monthly
            case .yearly: frequency = .yearly
            }
            event.recurrenceRules = frequency.map { [EKRecurrenceRule(recurrenceWith: $0, interval: 1, end: nil)] }
        }
        if replacesAlarms || original?.alarmOption != alarmOption {
            event.alarms = alarmOption == .none ? nil : [EKAlarm(relativeOffset: -TimeInterval(alarmOption.rawValue))]
        }
    }
}
