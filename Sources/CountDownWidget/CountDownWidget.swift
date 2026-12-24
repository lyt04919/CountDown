import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Color Hex 扩展
private extension Color {
    init(widgetHex: String) {
        let clean = widgetHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r, g, b: UInt64
        switch clean.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (184, 93, 59)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: 1
        )
    }
}

// MARK: - 多风格同步桌面组件设计令牌（独立编译，读取 payload.visualStyleRaw）
private enum WidgetPaperTheme {
    enum Style: String {
        case editorialPaper
        case butterHatch
        case native
        case basaltPeriod
    }

    static var activeStyle: Style = .editorialPaper

    static func apply(raw: String?) {
        activeStyle = raw.flatMap(Style.init(rawValue:)) ?? .editorialPaper
    }

    static func accent(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#D17A58") : Color(widgetHex: "#B85D3B")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#EFE8D6") : Color(widgetHex: "#222322")
        case .native:
            return isDark ? Color(widgetHex: "#E9B45C") : Color(widgetHex: "#B4791F")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#F2F3F3") : Color(widgetHex: "#1C1D1E")
        }
    }

    static func accentSoft(isDark: Bool) -> Color {
        switch activeStyle {
        case .butterHatch:
            return Color(widgetHex: "#F8E098").opacity(isDark ? 0.22 : 0.58)
        case .native:
            return Color(widgetHex: "#F2C97A").opacity(isDark ? 0.20 : 0.28)
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#27292B") : Color(widgetHex: "#EDEEEE")
        case .editorialPaper:
            return accent(isDark: isDark).opacity(isDark ? 0.18 : 0.12)
        }
    }

    static func canvasGradient(isDark: Bool) -> [Color] {
        switch activeStyle {
        case .editorialPaper:
            return isDark
                ? [Color(widgetHex: "#1B1815"), Color(widgetHex: "#161412")]
                : [Color(widgetHex: "#F7F3EE"), Color(widgetHex: "#F2EBE0")]
        case .butterHatch:
            let paper = isDark ? Color(widgetHex: "#1E1C19") : Color(widgetHex: "#F0EAD8")
            return [paper, paper]
        case .native:
            return isDark
                ? [Color(widgetHex: "#141A20"), Color(widgetHex: "#0B0B0D")]
                : [Color(widgetHex: "#DCE5EB"), Color(widgetHex: "#F6F6F4")]
        case .basaltPeriod:
            let fog = isDark ? Color(widgetHex: "#111213") : Color(widgetHex: "#EEEFEF")
            return [fog, fog]
        }
    }

    static func surface(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#231F1C") : Color(widgetHex: "#FCFAF7")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#2E2A26") : Color(widgetHex: "#FDFCF7")
        case .native:
            return isDark ? Color(widgetHex: "#2C2C30").opacity(0.68) : Color.white.opacity(0.75)
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#1C1D1F") : Color.white
        }
    }

    static func pillInactive(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#2F2A25") : Color(widgetHex: "#EAE3D6")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#322E29") : Color(widgetHex: "#E6DFC9")
        case .native:
            return isDark ? Color(widgetHex: "#2A2A2E") : Color(widgetHex: "#ECECE9")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#27292B") : Color(widgetHex: "#EDEEEE")
        }
    }

    static func hairline(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#38322C") : Color(widgetHex: "#E6DFD5")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#443E35") : Color(widgetHex: "#D9D2BD")
        case .native:
            return isDark ? Color(widgetHex: "#303034") : Color(widgetHex: "#DCDCD8")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#2A2C2E") : Color(widgetHex: "#E2E3E3")
        }
    }

    static func inkPrimary(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#EDE7DF") : Color(widgetHex: "#1E1F22")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#EFE8D6") : Color(widgetHex: "#222322")
        case .native:
            return isDark ? Color(widgetHex: "#F5F5F7") : Color(widgetHex: "#111113")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#F2F3F3") : Color(widgetHex: "#161718")
        }
    }

    static func inkSecondary(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#A69E95") : Color(widgetHex: "#767471")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#A69F8E") : Color(widgetHex: "#696457")
        case .native:
            return isDark ? Color(widgetHex: "#98989F") : Color(widgetHex: "#6E6E73")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#8F9294") : Color(widgetHex: "#7C7F81")
        }
    }

    static func inkMuted(isDark: Bool) -> Color {
        switch activeStyle {
        case .editorialPaper:
            return isDark ? Color(widgetHex: "#807971") : Color(widgetHex: "#8C8882")
        case .butterHatch:
            return isDark ? Color(widgetHex: "#736D60") : Color(widgetHex: "#ABA38C")
        case .native:
            return isDark ? Color(widgetHex: "#4A4A50") : Color(widgetHex: "#B4B4B9")
        case .basaltPeriod:
            return isDark ? Color(widgetHex: "#5E6163") : Color(widgetHex: "#B4B7B8")
        }
    }

    static var sageGreen: Color {
        switch activeStyle {
        case .butterHatch: return Color(widgetHex: "#218871")
        case .basaltPeriod: return Color(widgetHex: "#1C1D1E")
        case .native: return Color(widgetHex: "#3F7D58")
        case .editorialPaper: return Color(widgetHex: "#5C8A6D")
        }
    }

    static let slateOcean = Color(widgetHex: "#3D6373")

    static func serifTitle(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        switch activeStyle {
        case .editorialPaper, .butterHatch:
            return .system(size: size, weight: activeStyle == .butterHatch ? .bold : weight, design: .serif)
        case .native:
            return .system(size: size, weight: weight == .bold ? .semibold : weight, design: .default)
        case .basaltPeriod:
            return .system(size: size, weight: .bold, design: .default)
        }
    }

    static func serifNumber(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        switch activeStyle {
        case .editorialPaper, .butterHatch:
            return .system(size: size, weight: .bold, design: .serif).monospacedDigit()
        case .native:
            return .system(size: size, weight: .medium, design: .default).monospacedDigit()
        case .basaltPeriod:
            return .system(size: size, weight: weight, design: .default).monospacedDigit()
        }
    }
}

// MARK: - 小组件显示模式枚举（支持右键「编辑小组件」切换）
enum WidgetDisplayMode: String, AppEnum {
    case auto = "智能看板"
    case countdown = "专注倒数日"
    case todo = "今日待办"

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "显示模式"

    static var caseDisplayRepresentations: [WidgetDisplayMode: DisplayRepresentation] = [
        .auto: DisplayRepresentation(title: "智能看板", subtitle: "自动呈现焦点倒数与综合信息"),
        .countdown: DisplayRepresentation(title: "专注倒数日", subtitle: "突出显示倒数天数与进度"),
        .todo: DisplayRepresentation(title: "今日待办", subtitle: "在桌面直接勾选今日待办事项")
    ]
}

// MARK: - 可选倒数日实体（从共享 JSON 动态加载真实事件列表）
struct WidgetEventEntity: AppEntity {
    let id: String
    let title: String
    let categoryName: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "倒数日事件"
    static var defaultQuery = WidgetEventQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(categoryName)")
    }
}

struct WidgetEventQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetEventEntity] {
        let all = loadAllEntities()
        let set = Set(identifiers)
        return all.filter { set.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WidgetEventEntity] {
        loadAllEntities()
    }

    private func loadAllEntities() -> [WidgetEventEntity] {
        for url in WidgetCalendarMath.widgetDataURLs() {
            if let data = try? Data(contentsOf: url),
               let payload = try? JSONDecoder().decode(WidgetDataPayload.self, from: data),
               !payload.events.isEmpty {
                return payload.events.map {
                    WidgetEventEntity(id: $0.id, title: $0.title, categoryName: $0.categoryName)
                }
            }
        }
        return [
            WidgetEventEntity(id: "sample-1", title: "重点项目截止", categoryName: "工作"),
            WidgetEventEntity(id: "sample-2", title: "纪念日", categoryName: "纪念日")
        ]
    }
}

// MARK: - 小组件配置 Intent
struct CountDownWidgetConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "倒数日历设置"
    static var description = IntentDescription("自定义小组件显示的事件、模式与细节")

    @Parameter(title: "展示事件（留空自动优先）")
    var selectedEvent: WidgetEventEntity?

    @Parameter(title: "显示模式", default: .auto)
    var displayMode: WidgetDisplayMode

    @Parameter(title: "显示工作日", default: true)
    var showWorkdays: Bool

    @Parameter(title: "显示进度条", default: true)
    var showProgress: Bool
}

// MARK: - 桌面直接勾选待办 AppIntent（双向同步主程序与本地存储）
struct ToggleTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "切换待办状态"
    static var description = IntentDescription("直接在桌面小组件上完成或取消待办事项")

    @Parameter(title: "待办 ID")
    var todoId: String

    @Parameter(title: "已完成")
    var isCompleted: Bool

    init() {}

    init(todoId: String, isCompleted: Bool) {
        self.todoId = todoId
        self.isCompleted = isCompleted
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: todoId) else { return .result() }
        try WidgetTodoChange(todoId: id, isCompleted: isCompleted, date: Date()).save()
        DistributedNotificationCenter.default().postNotificationName(
            WidgetTodoChange.notificationName,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - 时间线条目
struct CountDownWidgetEntry: TimelineEntry {
    let date: Date
    let payload: WidgetDataPayload
    let configuration: CountDownWidgetConfigurationIntent
}

// MARK: - Widget 时间线提供器（7 天跨午夜自动演算，不依赖主应用唤醒）
struct CountDownTimelineProvider: AppIntentTimelineProvider {
    typealias Entry = CountDownWidgetEntry
    typealias Intent = CountDownWidgetConfigurationIntent

    func placeholder(in context: Context) -> CountDownWidgetEntry {
        let now = Date()
        return CountDownWidgetEntry(
            date: now,
            payload: makeDynamicPlaceholderPayload(referenceDate: now),
            configuration: CountDownWidgetConfigurationIntent()
        )
    }

    func snapshot(for configuration: CountDownWidgetConfigurationIntent, in context: Context) async -> CountDownWidgetEntry {
        let now = Date()
        return CountDownWidgetEntry(
            date: now,
            payload: loadCurrentPayload(referenceDate: now),
            configuration: configuration
        )
    }

    func timeline(for configuration: CountDownWidgetConfigurationIntent, in context: Context) async -> Timeline<CountDownWidgetEntry> {
        let now = Date()
        let payload = loadCurrentPayload(referenceDate: now)
        let cal = Calendar(identifier: .gregorian)
        let todayStart = cal.startOfDay(for: now)

        // 预生成当前节点 + 未来 7 天零点刷新节点，实现零点自动翻天/算天数
        var entries: [CountDownWidgetEntry] = [
            CountDownWidgetEntry(date: now, payload: payload, configuration: configuration)
        ]

        for dayOffset in 1...7 {
            if let midnight = cal.date(byAdding: .day, value: dayOffset, to: todayStart) {
                entries.append(
                    CountDownWidgetEntry(date: midnight, payload: payload, configuration: configuration)
                )
            }
        }

        return Timeline(entries: entries, policy: .atEnd)
    }

    private func loadCurrentPayload(referenceDate: Date) -> WidgetDataPayload {
        for url in WidgetCalendarMath.widgetDataURLs() {
            if let data = try? Data(contentsOf: url),
               var payload = try? JSONDecoder().decode(WidgetDataPayload.self, from: data) {
                for (_, change) in WidgetTodoChange.pending() {
                    if let index = payload.todos.firstIndex(where: { UUID(uuidString: $0.id) == change.todoId }) {
                        payload.todos[index].isCompleted = change.isCompleted
                    }
                }
                return payload
            }
        }
        return makeDynamicPlaceholderPayload(referenceDate: referenceDate)
    }

    private func makeDynamicPlaceholderPayload(referenceDate: Date) -> WidgetDataPayload {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: referenceDate)
        let d3 = cal.date(byAdding: .day, value: 3, to: today) ?? today
        let d12 = cal.date(byAdding: .day, value: 12, to: today) ?? today
        let dStart = cal.date(byAdding: .day, value: -18, to: today) ?? today
        let dAnniv = cal.date(byAdding: .day, value: -362, to: today) ?? today

        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy年MM月dd日"

        let lunar = WidgetCalendarMath.fullLunarMonthDay(for: today)
        let solar = WidgetCalendarMath.solarTerm(for: today)
        let lunarStr = solar != nil ? "\(lunar) · \(solar!)" : lunar

        let sampleEvents = [
            WidgetEventItem(
                id: "sample-1",
                title: "重点项目交付",
                subtitle: df.string(from: d3),
                targetDateString: df.string(from: d3),
                targetDate: d3,
                startDate: dStart,
                repeatRuleRaw: WidgetRepeatRule.none.rawValue,
                isElapsedAnniversary: false,
                includesToday: false,
                isLunar: false,
                daysRemaining: 3,
                isPast: false,
                categoryName: "工作",
                colorHex: "#B85D3B",
                iconName: "flame.fill",
                workingDays: 2,
                isPinned: true
            ),
            WidgetEventItem(
                id: "sample-2",
                title: "周年纪念日",
                subtitle: "始于 \(WidgetCalendarMath.shortDateKey(for: dAnniv))",
                targetDateString: df.string(from: dAnniv),
                targetDate: dAnniv,
                startDate: dAnniv,
                repeatRuleRaw: WidgetRepeatRule.none.rawValue,
                isElapsedAnniversary: true,
                includesToday: true,
                isLunar: false,
                daysRemaining: -362,
                isPast: true,
                categoryName: "纪念日",
                colorHex: "#5C8A6D",
                iconName: "sparkles",
                workingDays: nil,
                isPinned: false
            ),
            WidgetEventItem(
                id: "sample-3",
                title: "周末短途旅行",
                subtitle: df.string(from: d12),
                targetDateString: df.string(from: d12),
                targetDate: d12,
                startDate: dStart,
                repeatRuleRaw: WidgetRepeatRule.none.rawValue,
                isElapsedAnniversary: false,
                includesToday: false,
                isLunar: false,
                daysRemaining: 12,
                isPast: false,
                categoryName: "自定义",
                colorHex: "#3D6373",
                iconName: "airplane",
                workingDays: 8,
                isPinned: false
            )
        ]

        let sampleTodos = [
            WidgetTodoItem(
                id: "todo-sample-1",
                title: "整理本周工作与 DDL 清单",
                scheduledDate: today,
                timeTag: "今天 · 高优",
                isCompleted: false,
                priorityColorHex: "#B85D3B"
            ),
            WidgetTodoItem(
                id: "todo-sample-2",
                title: "完成 25 分钟专注番茄钟",
                scheduledDate: today,
                timeTag: "今天 · 普通",
                isCompleted: true,
                priorityColorHex: "#3D6373"
            )
        ]

        return WidgetDataPayload(
            lastUpdated: referenceDate,
            todayDateString: WidgetCalendarMath.monthDayWeekdayFormatter.string(from: today),
            todayLunarString: lunarStr,
            showWorkdaysOnly: true,
            events: sampleEvents,
            todos: sampleTodos
        )
    }
}

// MARK: - 语义解析辅助（统一处理自定义选择事件、今日到期、纪念日与工作日）
struct WidgetResolvedData {
    let entryDate: Date
    let payload: WidgetDataPayload
    let config: CountDownWidgetConfigurationIntent
    let offSet: Set<String>
    let makeupSet: Set<String>

    init(entry: CountDownWidgetEntry) {
        self.entryDate = entry.date
        self.payload = entry.payload
        self.config = entry.configuration
        self.offSet = Set(entry.payload.offDayKeys)
        self.makeupSet = Set(entry.payload.makeupDayKeys)
    }

    var sortedEvents: [WidgetEventItem] {
        var list = payload.events
        if let selectedId = config.selectedEvent?.id,
           let idx = list.firstIndex(where: { $0.id == selectedId }) {
            let picked = list.remove(at: idx)
            list.insert(picked, at: 0)
            return list
        }
        // 默认按置顶 + 未来最近排序
        return list.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
            let da = a.resolvedDaysRemaining(at: entryDate)
            let db = b.resolvedDaysRemaining(at: entryDate)
            if (da >= 0) != (db >= 0) { return da >= 0 }
            return abs(da) < abs(db)
        }
    }

    var primaryEvent: WidgetEventItem? {
        sortedEvents.first
    }

    var todayTodos: [WidgetTodoItem] {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: entryDate)
        let focused = payload.todos.filter { todo in
            guard let dueDate = todo.dueDate else { return !todo.isCompleted }
            let todoDay = cal.startOfDay(for: dueDate)
            return todoDay == today || (!todo.isCompleted && todoDay < today)
        }
        if !focused.isEmpty {
            return focused.sorted { a, b in
                if a.isCompleted != b.isCompleted { return !a.isCompleted }
                let aOverdue = !a.isCompleted && a.dueDate.map { cal.startOfDay(for: $0) < today } == true
                let bOverdue = !b.isCompleted && b.dueDate.map { cal.startOfDay(for: $0) < today } == true
                if aOverdue != bOverdue { return aOverdue }
                if a.priorityRank != b.priorityRank { return a.priorityRank < b.priorityRank }
                return a.scheduledDate < b.scheduledDate
            }
        }
        return payload.todos
            .filter { !$0.isCompleted }
            .sorted { a, b in
                let da = cal.startOfDay(for: a.scheduledDate)
                let db = cal.startOfDay(for: b.scheduledDate)
                if da != db { return da < db }
                return a.priorityRank < b.priorityRank
            }
    }

    var liveDateString: String {
        WidgetCalendarMath.monthDayWeekdayFormatter.string(from: entryDate)
    }

    var liveLunarString: String {
        let lunar = WidgetCalendarMath.fullLunarMonthDay(for: entryDate)
        if let term = WidgetCalendarMath.solarTerm(for: entryDate) {
            return "\(lunar) · \(term)"
        }
        return lunar
    }

    func showWorkdays(for event: WidgetEventItem) -> Bool {
        config.showWorkdays && payload.showWorkdaysOnly && !event.resolvedIsElapsedAnniversary(at: entryDate)
    }

    func formattedHeroNumber(for event: WidgetEventItem) -> (main: String, unit: String, isToday: Bool) {
        if event.resolvedIsElapsedAnniversary(at: entryDate) {
            let elapsed = event.resolvedElapsedDays(at: entryDate)
            return ("\(elapsed)", event.includesToday ? "第 \(elapsed) 天" : "已 \(elapsed) 天", false)
        }
        let days = event.resolvedDaysRemaining(at: entryDate)
        if days == 0 {
            return ("今天", "就是今天", true)
        } else if days > 0 {
            return ("\(days)", "天后", false)
        } else {
            return ("\(abs(days))", "天前", false)
        }
    }

    func shortTag(for event: WidgetEventItem) -> String {
        if event.resolvedIsElapsedAnniversary(at: entryDate) {
            let elapsed = event.resolvedElapsedDays(at: entryDate)
            return event.includesToday ? "第\(elapsed)天" : "已\(elapsed)天"
        }
        let days = event.resolvedDaysRemaining(at: entryDate)
        if days == 0 { return "今天" }
        return days > 0 ? "\(days)天" : "\(abs(days))天前"
    }

    func subtitleText(for event: WidgetEventItem) -> String {
        if event.resolvedIsElapsedAnniversary(at: entryDate) {
            return event.resolvedMilestoneBadge(at: entryDate) ?? event.subtitle
        }
        let days = event.resolvedDaysRemaining(at: entryDate)
        if days == 0 {
            return "就在今天 · \(event.targetDateString)"
        }
        return event.targetDateString.isEmpty ? event.subtitle : event.targetDateString
    }
}

// MARK: - 小组件视图入口（支持满彩与桌面失焦透明态自动适配）
struct CountDownWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    @Environment(\.widgetRenderingMode) var renderingMode
    @Environment(\.colorScheme) private var colorScheme
    var entry: CountDownTimelineProvider.Entry

    var body: some View {
        let model = WidgetResolvedData(entry: entry)
        let _ = WidgetPaperTheme.apply(raw: entry.payload.visualStyleRaw)
        let accentHex = model.primaryEvent?.colorHex ?? "#B85D3B"
        let isDark = colorScheme == .dark

        Group {
            switch family {
            case .systemSmall:
                SmallWidgetView(model: model)
            case .systemMedium:
                MediumWidgetView(model: model)
            case .systemLarge:
                LargeWidgetView(model: model)
            default:
                SmallWidgetView(model: model)
            }
        }
        .containerBackground(for: .widget) {
            if renderingMode == .fullColor {
                ZStack {
                    LinearGradient(
                        colors: WidgetPaperTheme.canvasGradient(isDark: isDark),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if WidgetPaperTheme.activeStyle == .native {
                        RadialGradient(
                            colors: [Color(widgetHex: "#F2C97A").opacity(isDark ? 0.16 : 0.34), .clear],
                            center: .topTrailing,
                            startRadius: 4,
                            endRadius: 210
                        )
                    } else if WidgetPaperTheme.activeStyle == .editorialPaper {
                        Color(widgetHex: accentHex)
                            .opacity(isDark ? 0.06 : 0.035)
                    }
                }
            } else {
                Color.clear
            }
        }
    }
}

// MARK: - 极细进度条组件
private struct WidgetProgressBar: View {
    @Environment(\.colorScheme) private var colorScheme
    let progress: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(WidgetPaperTheme.pillInactive(isDark: colorScheme == .dark))
                Capsule()
                    .fill(color)
                    .frame(width: max(geo.size.width * min(max(progress, 0.08), 1.0), 8))
                    .widgetAccentable()
            }
        }
        .frame(height: 3.5)
    }
}

// MARK: - 小号桌面组件 (systemSmall: 1x1 专注倒数 / 极简待办)
struct SmallWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let model: WidgetResolvedData

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        if model.config.displayMode == .todo {
            smallTodoView
        } else if let topEvent = model.primaryEvent {
            smallCountdownView(for: topEvent)
        } else {
            smallEmptyDateView
        }
    }

    private func smallCountdownView(for topEvent: WidgetEventItem) -> some View {
        let themeColor = Color(widgetHex: topEvent.colorHex)
        let hero = model.formattedHeroNumber(for: topEvent)
        let isAnniversary = topEvent.resolvedIsElapsedAnniversary(at: model.entryDate)
        let days = topEvent.resolvedDaysRemaining(at: model.entryDate)
        let workdays = topEvent.resolvedWorkingDays(at: model.entryDate, offDayKeys: model.offSet, makeupDayKeys: model.makeupSet)

        return VStack(alignment: .leading, spacing: 6) {
            // 顶部：图标 + 分类胶囊 + 置顶标记
            HStack(spacing: 5) {
                Image(systemName: topEvent.iconName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(themeColor)
                    .widgetAccentable()

                Text(topEvent.categoryName)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(themeColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(themeColor.opacity(0.14)))

                Spacer()

                if topEvent.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(themeColor.opacity(0.85))
                }
            }

            Spacer(minLength: 0)

            // 中间：醒目大数字 / 就是今天
            if hero.isToday {
                Text("今天")
                    .font(WidgetPaperTheme.serifTitle(32, weight: .bold))
                    .foregroundStyle(themeColor)
                    .widgetAccentable()
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .semibold))
                    Text("就是今天")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundStyle(themeColor.opacity(0.9))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    if isAnniversary && topEvent.includesToday {
                        Text("第")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    } else if isAnniversary {
                        Text("已")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    }

                    Text(hero.main)
                        .font(WidgetPaperTheme.serifNumber(38, weight: .bold))
                        .foregroundStyle(themeColor)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .widgetAccentable()

                    Text(isAnniversary ? "天" : hero.unit)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                }

                if model.showWorkdays(for: topEvent), days > 0 {
                    Text("\(workdays) 个工作日")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(themeColor.opacity(0.85))
                }
            }

            Spacer(minLength: 0)

            // 底部：事件标题 + 副标题 + 进度条
            VStack(alignment: .leading, spacing: 3) {
                Text(topEvent.title)
                    .font(WidgetPaperTheme.serifTitle(14, weight: .semibold))
                    .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                    .lineLimit(1)

                Text(model.subtitleText(for: topEvent))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    .lineLimit(1)

                if model.config.showProgress {
                    WidgetProgressBar(
                        progress: topEvent.resolvedProgress(at: model.entryDate),
                        color: themeColor
                    )
                    .padding(.top, 2)
                }
            }
        }
        .padding(14)
        .widgetURL(URL(string: "countdown://event/\(topEvent.id)"))
    }

    private var smallTodoView: some View {
        let todos = model.todayTodos
        let doneCount = todos.filter { $0.isCompleted }.count
        let accent = WidgetPaperTheme.accent(isDark: isDark)

        return VStack(alignment: .leading, spacing: 7) {
            Link(destination: URL(string: "countdown://todo")!) {
                HStack(spacing: 5) {
                    Image(systemName: "checklist")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent)
                        .widgetAccentable()
                    Text("今日待办")
                        .font(WidgetPaperTheme.serifTitle(12.5, weight: .semibold))
                        .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                    Spacer()
                    Text("\(doneCount)/\(todos.count)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                }
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(WidgetPaperTheme.hairline(isDark: isDark))
                .frame(height: 1)

            if todos.isEmpty {
                Spacer()
                VStack(spacing: 4) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(WidgetPaperTheme.sageGreen)
                    Text("今日无待办")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                }
                .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(todos.prefix(3)) { todo in
                        Button(intent: ToggleTodoIntent(todoId: todo.id, isCompleted: !todo.isCompleted)) {
                            HStack(spacing: 6) {
                                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.sageGreen : Color(widgetHex: todo.priorityColorHex))
                                    .widgetAccentable()
                                Text(todo.title)
                                    .font(.system(size: 11, weight: .medium))
                                    .strikethrough(todo.isCompleted)
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.inkMuted(isDark: isDark) : WidgetPaperTheme.inkPrimary(isDark: isDark))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(14)
    }

    private var smallEmptyDateView: some View {
        let accent = WidgetPaperTheme.accent(isDark: isDark)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
                Text("倒数日历")
                    .font(WidgetPaperTheme.serifTitle(12.5, weight: .semibold))
                    .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                Spacer()
            }
            Spacer()
            Text(model.liveDateString)
                .font(WidgetPaperTheme.serifTitle(15, weight: .semibold))
                .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
            Text(model.liveLunarString)
                .font(.system(size: 11))
                .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
            Spacer()
        }
        .padding(14)
        .widgetURL(URL(string: "countdown://open"))
    }
}

// MARK: - 中号桌面组件 (systemMedium: 2x1 双列仪表盘 / 交互待办看板)
struct MediumWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let model: WidgetResolvedData

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        let accent = WidgetPaperTheme.accent(isDark: isDark)
        VStack(spacing: 8) {
            // 顶栏：应用标识 + 实时演算的公农历与节气
            HStack(spacing: 6) {
                Image(systemName: "hourglass.bottomhalf.filled")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
                    .widgetAccentable()

                Text("倒数日历")
                    .font(WidgetPaperTheme.serifTitle(12.5, weight: .semibold))
                    .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))

                Spacer()

                Text("\(model.liveDateString) · \(model.liveLunarString)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    .lineLimit(1)
            }

            Rectangle()
                .fill(WidgetPaperTheme.hairline(isDark: isDark))
                .frame(height: 1)

            if model.config.displayMode == .todo {
                mediumTodoBody
            } else {
                mediumCountdownBody
            }
        }
        .padding(14)
    }

    private var mediumCountdownBody: some View {
        HStack(spacing: 12) {
            // 左侧列：焦点倒数日大卡片（点击直达事件）
            if let topEvent = model.primaryEvent {
                let themeColor = Color(widgetHex: topEvent.colorHex)
                let hero = model.formattedHeroNumber(for: topEvent)
                let isAnniversary = topEvent.resolvedIsElapsedAnniversary(at: model.entryDate)
                let days = topEvent.resolvedDaysRemaining(at: model.entryDate)
                let workdays = topEvent.resolvedWorkingDays(at: model.entryDate, offDayKeys: model.offSet, makeupDayKeys: model.makeupSet)

                Link(destination: URL(string: "countdown://event/\(topEvent.id)")!) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Text(topEvent.categoryName)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(themeColor)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(themeColor.opacity(0.14)))

                            if topEvent.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: 8))
                                    .foregroundStyle(themeColor)
                            }
                            Spacer()
                        }

                        Text(topEvent.title)
                            .font(WidgetPaperTheme.serifTitle(14, weight: .semibold))
                            .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                            .lineLimit(1)

                        Spacer(minLength: 0)

                        if hero.isToday {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("今天")
                                    .font(WidgetPaperTheme.serifTitle(24, weight: .bold))
                            }
                            .foregroundStyle(themeColor)
                            .widgetAccentable()
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 2.5) {
                                if isAnniversary {
                                    Text(topEvent.includesToday ? "第" : "已")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                                }
                                Text(hero.main)
                                    .font(WidgetPaperTheme.serifNumber(29, weight: .bold))
                                    .foregroundStyle(themeColor)
                                    .minimumScaleFactor(0.75)
                                    .lineLimit(1)
                                    .widgetAccentable()
                                Text(isAnniversary ? "天" : hero.unit)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                            }
                        }

                        if model.showWorkdays(for: topEvent), days > 0 {
                            Text("\(workdays) 个工作日")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                        } else {
                            Text(model.subtitleText(for: topEvent))
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                                .lineLimit(1)
                        }

                        if model.config.showProgress {
                            WidgetProgressBar(
                                progress: topEvent.resolvedProgress(at: model.entryDate),
                                color: themeColor
                            )
                            .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(WidgetPaperTheme.surface(isDark: isDark))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(WidgetPaperTheme.hairline(isDark: isDark), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            // 右侧列：后续最多 4 个即将来临事件清单（每行可点击直达）
            let upcoming = Array(model.sortedEvents.dropFirst().prefix(4))
            if !upcoming.isEmpty {
                VStack(alignment: .leading, spacing: 5.5) {
                    ForEach(upcoming) { evt in
                        let evtColor = Color(widgetHex: evt.colorHex)
                        Link(destination: URL(string: "countdown://event/\(evt.id)")!) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(evtColor)
                                    .frame(width: 5.5, height: 5.5)
                                    .widgetAccentable()

                                Text(evt.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                                    .lineLimit(1)

                                Spacer(minLength: 4)

                                Text(model.shortTag(for: evt))
                                    .font(WidgetPaperTheme.serifNumber(10, weight: .bold))
                                    .foregroundStyle(evtColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(evtColor.opacity(0.12)))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            } else {
                VStack(alignment: .center, spacing: 4) {
                    Spacer()
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 16))
                        .foregroundStyle(WidgetPaperTheme.inkMuted(isDark: isDark))
                    Text("无更多即将来临事件")
                        .font(.system(size: 10))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var mediumTodoBody: some View {
        let todos = model.todayTodos
        let done = todos.filter { $0.isCompleted }.count
        let ratio = todos.isEmpty ? 1.0 : Double(done) / Double(todos.count)
        let accent = WidgetPaperTheme.accent(isDark: isDark)

        return HStack(spacing: 12) {
            // 左侧：完成率环
            Link(destination: URL(string: "countdown://todo")!) {
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .stroke(WidgetPaperTheme.pillInactive(isDark: isDark), lineWidth: 5.5)
                            .frame(width: 52, height: 52)
                        Circle()
                            .trim(from: 0, to: ratio)
                            .rotation(.degrees(-90))
                            .stroke(accent, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                            .frame(width: 52, height: 52)
                            .widgetAccentable()
                        Text("\(done)/\(todos.count)")
                            .font(WidgetPaperTheme.serifNumber(13, weight: .bold))
                            .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                    }

                    Text("今日待办")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                }
                .frame(width: 92)
                .frame(maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(WidgetPaperTheme.surface(isDark: isDark))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(WidgetPaperTheme.hairline(isDark: isDark), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // 右侧：可直接在桌面勾选的待办列表
            if todos.isEmpty {
                VStack(spacing: 4) {
                    Spacer()
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(WidgetPaperTheme.sageGreen)
                    Text("今日待办已全部清空")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(todos.prefix(4)) { todo in
                        Button(intent: ToggleTodoIntent(todoId: todo.id, isCompleted: !todo.isCompleted)) {
                            HStack(spacing: 7) {
                                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.sageGreen : Color(widgetHex: todo.priorityColorHex))
                                    .widgetAccentable()
                                Text(todo.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .strikethrough(todo.isCompleted)
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.inkMuted(isDark: isDark) : WidgetPaperTheme.inkPrimary(isDark: isDark))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            }
        }
    }
}

// MARK: - 大号桌面组件 (systemLarge: 2x2 迷你月历 + 倒数日 + 可勾选待办全景)
struct LargeWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let model: WidgetResolvedData
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        let accent = WidgetPaperTheme.accent(isDark: isDark)
        VStack(spacing: 9) {
            // 1. 顶栏：年月 + 今日农历/节气 + 年度进度
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "hourglass.bottomhalf.filled")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(accent)
                        .widgetAccentable()
                    Text(WidgetCalendarMath.monthYearFormatter.string(from: model.entryDate))
                        .font(WidgetPaperTheme.serifTitle(14.5, weight: .semibold))
                        .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                }

                Text(model.liveLunarString)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(WidgetPaperTheme.accentSoft(isDark: isDark)))

                Spacer()

                Text("本年 \(Int(yearProgress(at: model.entryDate) * 100))%")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
            }

            Rectangle()
                .fill(WidgetPaperTheme.hairline(isDark: isDark))
                .frame(height: 1)

            // 2. 主体双栏：左迷你月历 (56%) + 右侧倒数日与待办 (44%)
            HStack(alignment: .top, spacing: 12) {
                miniCalendarPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Rectangle()
                    .fill(WidgetPaperTheme.hairline(isDark: isDark))
                    .frame(width: 1)

                rightDashboardPane
                    .frame(width: 142)
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(14)
    }

    // 左侧迷你月历网格
    private var miniCalendarPane: some View {
        let gridDays = buildMonthDays(around: model.entryDate)
        let eventDateColors = mapEventColorsByDay(around: model.entryDate)
        let todoDays = mapTodoDays()
        let accent = WidgetPaperTheme.accent(isDark: isDark)

        return VStack(spacing: 4) {
            // 星期表头
            HStack(spacing: 0) {
                ForEach(weekdays.indices, id: \.self) { idx in
                    Text(weekdays[idx])
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(idx >= 5 ? accent.opacity(0.85) : WidgetPaperTheme.inkSecondary(isDark: isDark))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)

            // 6 行 × 7 列日期矩阵
            ForEach(0..<6, id: \.self) { rowIdx in
                HStack(spacing: 2) {
                    ForEach(0..<7, id: \.self) { colIdx in
                        let cell = gridDays[rowIdx * 7 + colIdx]
                        MiniDayCellView(
                            cell: cell,
                            dotHex: eventDateColors[cell.dateKey],
                            hasTodo: todoDays.contains(cell.dateKey),
                            isDark: isDark
                        )
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private struct MiniDayCellView: View {
        let cell: MiniDayCell
        let dotHex: String?
        let hasTodo: Bool
        let isDark: Bool

        var body: some View {
            let accent = WidgetPaperTheme.accent(isDark: isDark)
            let dayColor: Color = cell.isToday
                ? accent
                : (cell.isCurrentMonth ? WidgetPaperTheme.inkPrimary(isDark: isDark) : WidgetPaperTheme.inkMuted(isDark: isDark).opacity(0.42))
            let subColor: Color = cell.isCurrentMonth ? WidgetPaperTheme.inkSecondary(isDark: isDark).opacity(0.9) : WidgetPaperTheme.inkMuted(isDark: isDark).opacity(0.35)
            let bgColor: Color = cell.isToday
                ? WidgetPaperTheme.accentSoft(isDark: isDark)
                : (cell.isWeekend ? WidgetPaperTheme.pillInactive(isDark: isDark).opacity(isDark ? 0.35 : 0.45) : Color.clear)
            let borderColor: Color = cell.isToday ? accent.opacity(0.5) : Color.clear

            Link(destination: URL(string: "countdown://date/\(cell.dateKey)")!) {
                VStack(spacing: 1) {
                    Text("\(cell.day)")
                        .font(WidgetPaperTheme.serifNumber(11.5, weight: cell.isToday ? .bold : .medium))
                        .foregroundStyle(dayColor)
                        .widgetAccentable(cell.isToday)

                    if let term = cell.solarTerm {
                        Text(term)
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                    } else {
                        Text(cell.lunar)
                            .font(.system(size: 7.5))
                            .foregroundStyle(subColor)
                            .lineLimit(1)
                    }

                    HStack(spacing: 2) {
                        if let hex = dotHex {
                            Circle()
                                .fill(Color(widgetHex: hex))
                                .frame(width: 3.5, height: 3.5)
                                .widgetAccentable()
                        }
                        if hasTodo {
                            Circle()
                                .fill(WidgetPaperTheme.sageGreen)
                                .frame(width: 3.5, height: 3.5)
                        }
                    }
                    .frame(height: 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(bgColor))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(borderColor, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // 右侧焦点倒数 + 待办列表
    private var rightDashboardPane: some View {
        let todos = model.todayTodos
        let done = todos.filter { $0.isCompleted }.count

        return VStack(alignment: .leading, spacing: 7) {
            if let topEvent = model.primaryEvent {
                let themeColor = Color(widgetHex: topEvent.colorHex)
                let hero = model.formattedHeroNumber(for: topEvent)
                let isAnniversary = topEvent.resolvedIsElapsedAnniversary(at: model.entryDate)

                Link(destination: URL(string: "countdown://event/\(topEvent.id)")!) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: topEvent.iconName)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(themeColor)
                            Text(topEvent.title)
                                .font(WidgetPaperTheme.serifTitle(12, weight: .semibold))
                                .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                                .lineLimit(1)
                        }

                        if hero.isToday {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("就是今天")
                                    .font(WidgetPaperTheme.serifTitle(18, weight: .bold))
                            }
                            .foregroundStyle(themeColor)
                            .widgetAccentable()
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                if isAnniversary {
                                    Text(topEvent.includesToday ? "第" : "已")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                                }
                                Text(hero.main)
                                    .font(WidgetPaperTheme.serifNumber(25, weight: .bold))
                                    .foregroundStyle(themeColor)
                                    .widgetAccentable()
                                Text(isAnniversary ? "天" : hero.unit)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                            }
                        }

                        if model.config.showProgress {
                            WidgetProgressBar(
                                progress: topEvent.resolvedProgress(at: model.entryDate),
                                color: themeColor
                            )
                            .padding(.top, 1)
                        }
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(WidgetPaperTheme.surface(isDark: isDark))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(WidgetPaperTheme.hairline(isDark: isDark), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            // 后续 2 个倒数日紧凑行
            ForEach(model.sortedEvents.dropFirst().prefix(2)) { evt in
                let evtColor = Color(widgetHex: evt.colorHex)
                Link(destination: URL(string: "countdown://event/\(evt.id)")!) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(evtColor)
                            .frame(width: 5, height: 5)
                            .widgetAccentable()
                        Text(evt.title)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(WidgetPaperTheme.inkPrimary(isDark: isDark))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text(model.shortTag(for: evt))
                            .font(WidgetPaperTheme.serifNumber(10, weight: .bold))
                            .foregroundStyle(evtColor)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(WidgetPaperTheme.hairline(isDark: isDark))
                .frame(height: 1)

            // 底部今日待办交互区
            Link(destination: URL(string: "countdown://todo")!) {
                HStack {
                    Text("今日待办")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                    Spacer()
                    Text("\(done)/\(todos.count)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(WidgetPaperTheme.inkSecondary(isDark: isDark))
                }
            }
            .buttonStyle(.plain)

            if todos.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 10.5))
                        .foregroundStyle(WidgetPaperTheme.sageGreen)
                    Text("暂无待办")
                        .font(.system(size: 10))
                        .foregroundStyle(WidgetPaperTheme.inkMuted(isDark: isDark))
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(todos.prefix(3)) { todo in
                        Button(intent: ToggleTodoIntent(todoId: todo.id, isCompleted: !todo.isCompleted)) {
                            HStack(spacing: 5) {
                                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.sageGreen : Color(widgetHex: todo.priorityColorHex))
                                    .widgetAccentable()
                                Text(todo.title)
                                    .font(.system(size: 10.5))
                                    .strikethrough(todo.isCompleted)
                                    .foregroundStyle(todo.isCompleted ? WidgetPaperTheme.inkMuted(isDark: isDark) : WidgetPaperTheme.inkPrimary(isDark: isDark))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - 迷你月历数据构建
    private struct MiniDayCell {
        let dateKey: String
        let day: Int
        let isCurrentMonth: Bool
        let isToday: Bool
        let isWeekend: Bool
        let lunar: String
        let solarTerm: String?
    }

    private func buildMonthDays(around referenceDate: Date) -> [MiniDayCell] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let comps = cal.dateComponents([.year, .month], from: referenceDate)
        guard let firstOfMonth = cal.date(from: comps) else { return [] }
        let weekday = cal.component(.weekday, from: firstOfMonth)
        let offsetFromMonday = (weekday + 5) % 7
        guard let gridStart = cal.date(byAdding: .day, value: -offsetFromMonday, to: firstOfMonth) else { return [] }

        var cells: [MiniDayCell] = []
        for idx in 0..<42 {
            let date = cal.date(byAdding: .day, value: idx, to: gridStart) ?? gridStart
            let dayNum = cal.component(.day, from: date)
            let inMonth = cal.isDate(date, equalTo: firstOfMonth, toGranularity: .month)
            let isToday = cal.isDate(date, inSameDayAs: referenceDate)
            let col = idx % 7
            let isWeekend = (col == 5 || col == 6)
            cells.append(
                MiniDayCell(
                    dateKey: WidgetCalendarMath.shortDateKey(for: date),
                    day: dayNum,
                    isCurrentMonth: inMonth,
                    isToday: isToday,
                    isWeekend: isWeekend,
                    lunar: WidgetCalendarMath.shortLunarString(for: date),
                    solarTerm: WidgetCalendarMath.solarTerm(for: date)
                )
            )
        }
        return cells
    }

    private func mapEventColorsByDay(around referenceDate: Date) -> [String: String] {
        var map: [String: String] = [:]
        for evt in model.payload.events {
            let occ = evt.nextOccurrence(at: referenceDate)
            let key = WidgetCalendarMath.shortDateKey(for: occ)
            if map[key] == nil {
                map[key] = evt.colorHex
            }
        }
        return map
    }

    private func mapTodoDays() -> Set<String> {
        var keys = Set<String>()
        for todo in model.payload.todos where !todo.isCompleted {
            if let dueDate = todo.dueDate {
                keys.insert(WidgetCalendarMath.shortDateKey(for: dueDate))
            }
        }
        return keys
    }

    private func yearProgress(at referenceDate: Date) -> Double {
        let cal = Calendar(identifier: .gregorian)
        let yr = cal.component(.year, from: referenceDate)
        guard let start = cal.date(from: DateComponents(year: yr, month: 1, day: 1)),
              let end = cal.date(from: DateComponents(year: yr + 1, month: 1, day: 1)) else {
            return 0.5
        }
        return referenceDate.timeIntervalSince(start) / end.timeIntervalSince(start)
    }
}

// MARK: - Widget 注册入口
@main
struct CountDownWidget: Widget {
    let kind: String = "com.liyuteng.CountDown.Widget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: CountDownWidgetConfigurationIntent.self,
            provider: CountDownTimelineProvider()
        ) { entry in
            CountDownWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("倒数日历")
        .description("在 macOS 桌面与通知中心即时掌握倒数日、迷你月历与可勾选待办事项")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
