import Foundation
import SwiftUI
import Combine
@preconcurrency import UserNotifications
import AppKit
import WidgetKit

// MARK: - 专注通知代理（前台运行时也能弹出横幅通知与提示音）
final class AppNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = AppNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
}

// MARK: - 倒数日排序选项
enum CountdownSortOption: String, CaseIterable, Identifiable {
    case pinnedFirst = "置顶优先"
    case custom = "自定拖拽"
    case daysAsc = "最近到期"
    case daysDesc = "最远到期"
    case titleAsc = "名称 A-Z"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .pinnedFirst: return "pin.fill"
        case .custom: return "hand.draw"
        case .daysAsc: return "arrow.up.forward"
        case .daysDesc: return "arrow.down.forward"
        case .titleAsc: return "textformat"
        }
    }
}

// MARK: - 右侧面板主分段（四合一胶囊：日程 | 倒数日 | 待办 | 计时）
enum SidebarMainTab: String, CaseIterable, Identifiable {
    case schedule = "日程"
    case countdown = "倒数日"
    case todo = "待办"
    case focusTimer = "计时"

    var id: String { rawValue }
}

// MARK: - 待办过滤模式
enum TodoFilterMode: String, CaseIterable, Identifiable {
    case today = "今日"
    case selectedDay = "选中日期"
    case all = "全部"

    var id: String { rawValue }
}

// MARK: - 番茄工作法阶段枚举
enum PomodoroPhase: String, CaseIterable, Codable {
    case focus = "专注"
    case shortBreak = "短休"
    case longBreak = "长休"

    var defaultMinutes: Int {
        switch self {
        case .focus: return 25
        case .shortBreak: return 5
        case .longBreak: return 15
        }
    }

    var themeColorHex: String {
        switch self {
        case .focus: return "#B85D3B"      // 复古陶土红
        case .shortBreak: return "#5C8A6D" // 鼠尾草绿
        case .longBreak: return "#3D6373"  // 深海石青
        }
    }

    var icon: String {
        switch self {
        case .focus: return "flame.fill"
        case .shortBreak: return "cup.and.saucer.fill"
        case .longBreak: return "leaf.fill"
        }
    }
}

// MARK: - 沉浸全屏时钟皮肤
enum ZenClockSkin: String, CaseIterable, Codable {
    case flipClock = "翻页时钟"
    case minimalistDark = "呼吸极简"
}

// MARK: - 菜单栏小组件模式（支持直接连接并显示呼吸专注小组件）
enum MenuBarExtraTab: String, CaseIterable, Identifiable {
    case focus = "专注计时"
    case overview = "倒数日与待办"

    var id: String { rawValue }
}

// MARK: - 专注计时预设档位
enum FocusDurationOption: Int, CaseIterable, Identifiable {
    case fifteen = 15
    case twentyFive = 25
    case fortyFive = 45

    var id: Int { rawValue }
    var title: String { "\(rawValue)m" }
}

// MARK: - 全局工作台状态管理 (ViewModel)
@MainActor
final class WorkbenchStore: ObservableObject {
    // 浏览与选中日期
    @Published var displayedMonthDate: Date {
        didSet { invalidateGridCache() }
    }
    @Published var selectedDate: Date {
        didSet {
            todoDraftDate = selectedDate
            if Calendar.current.isDate(selectedDate, inSameDayAs: nowDate) {
                scheduleScopeMode = .upcoming14Days
            } else {
                scheduleScopeMode = .selectedDay
            }
        }
    }
    @Published var nowDate: Date = Date()

    // 界面状态与配置
    @Published var mainTab: SidebarMainTab = .countdown
    @Published var selectedCategory: EventCategory = .all
    @Published var showWorkdaysOnly: Bool = false {
        didSet { savePreferences() }
    }
    @Published var isSidebarCollapsed: Bool = false {
        didSet { savePreferences() }
    }
    @Published var showWeekNumbers: Bool = true {
        didSet { savePreferences() }
    }
    @Published var isDarkMode: Bool = false {
        didSet { savePreferences() }
    }
    @Published var appDesignStyle: AppDesignStyle = .editorialPaper {
        didSet {
            savePreferences()
            scheduleWidgetExport()
        }
    }
    @Published var isWindowPinnedOnTop: Bool = false {
        didSet { savePreferences() }
    }

    // 待办过滤模式、目标录入日期与聚焦触发器
    @Published var todoFilterMode: TodoFilterMode = .today
    @Published var todoDraftDate: Date = Date()
    @Published var shouldFocusTodoInput: Bool = false

    // 日程显示范围模式（近 14 天 / 选中日期）
    @Published var scheduleScopeMode: ScheduleScopeMode = .upcoming14Days

    // 联动脉冲高亮的日期
    @Published var pulsedDate: Date? = nil

    // 海报工坊当前预览的事件
    @Published var posterTargetEvent: CountdownEvent? = nil

    // 当前选中的倒数日/纪念日详情事件 ID
    @Published var selectedDetailEventId: UUID? = nil

    var selectedDetailEvent: CountdownEvent? {
        guard let id = selectedDetailEventId else { return nil }
        return countdowns.first(where: { $0.id == id })
    }

    // 菜单栏下拉紧凑工作台当前是否正处于展示状态
    @Published var isCompactMenuBarPresented: Bool = false

    // 正在编辑的倒数日（编辑模态）
    @Published var editingEvent: CountdownEvent? = nil

    // 正在编辑的待办事项（窗口内模态浮层）
    @Published var editingTodo: TodoItem? = nil

    // 正在新建或编辑的系统日历日程（窗口内模态浮层）
    @Published var editingScheduleDraft: CalendarScheduleDraft? = nil

    // 添加倒数日全景界面激活状态与预填日期
    @Published var isAddCountdownViewActive: Bool = false
    @Published var addCountdownPreloadedDate: Date = Date()

    // 数据源
    @Published var countdowns: [CountdownEvent] = [] {
        didSet {
            scheduleStateSave()
            invalidateGridCache()
            if !isApplyingRemoteSync {
                scheduleAppleSync()
            }
        }
    }
    @Published var todos: [TodoItem] = [] {
        didSet {
            scheduleStateSave()
            invalidateGridCache()
            if !isApplyingRemoteSync {
                scheduleAppleSync()
            }
        }
    }

    // 倒数日搜索关键字与排序方式
    @Published var countdownSearchText: String = ""
    @Published var countdownSortOption: CountdownSortOption = .pinnedFirst

    // 专注与待办联动状态（基于待办 ID 的响应式同步，消除值类型副本不同步的 bug）
    @Published var linkedFocusTodoId: UUID? = nil

    var linkedFocusTodo: TodoItem? {
        guard let id = linkedFocusTodoId else { return nil }
        return todos.first(where: { $0.id == id })
    }

    // 自定义选中的菜单栏常驻事件 ID
    @Published var userSelectedPrimaryEventId: UUID? = nil {
        didSet { savePreferences() }
    }

    // 专注番茄钟升级状态
    @Published var currentPomodoroPhase: PomodoroPhase = .focus
    @Published var currentCycleIndex: Int = 1 // 1..4 轮次
    @Published var targetEndTime: Date? = nil
    @Published var isZenModeActive: Bool = false
    @Published var zenClockSkin: ZenClockSkin = .flipClock {
        didSet { savePreferences() }
    }
    @Published var zenClockTheme: ZenClockTheme = .carbonDark {
        didSet { savePreferences() }
    }
    @Published var menuBarTitleStyle: MenuBarTitleStyle = .smart {
        didSet { savePreferences() }
    }
    @Published var menuBarCustomTemplate: String = "{title} · {days}天" {
        didSet { savePreferences() }
    }
    @Published var menuBarShowIcon: Bool = true {
        didSet { savePreferences() }
    }
    @Published var menuBarUseShortUnit: Bool = true {
        didSet { savePreferences() }
    }
    @Published var isPreferencesSheetPresented: Bool = false
    @Published var preferredSettingsTabRaw: String = "常规"
    @Published var menuBarTab: MenuBarExtraTab = .overview
    @Published var todayPomodoroCount: Int = 0
    @Published var selectedFocusMinutes: Int = 25
    @Published var focusRemainingSeconds: Int = 25 * 60
    @Published var isFocusRunning: Bool = false
    @Published var focusTotalMinutesToday: Int = 0
    @Published var focusCompletedCelebration: Bool = false
    private var lastFocusRecordDate: String = ""

    // 拖拽排序状态
    @Published var draggingCountdownId: UUID? = nil

    // 月历网格缓存（避免每秒 liveClock 触发 42 个格子重绘）
    @Published private(set) var cachedMonthRows: [CalendarWeekRow] = []

    private var clockCancellable: AnyCancellable?
    private let storageURL: URL
    private let preferencesURL: URL
    private var lastCachedMonthStart: Date?
    @Published private(set) var stateStorageError: String?
    private(set) var canSaveState = true
    private var isLoadingPreferences = false
    private var stateNeedsSave = false
    private var stateSaveWorkItem: DispatchWorkItem?
    private let widgetExportQueue = DispatchQueue(label: "CountDown.widget-export", qos: .utility)
    private var widgetExportWorkItem: DispatchWorkItem?
    private var appleSyncWorkItem: DispatchWorkItem?
    private var isApplyingRemoteSync: Bool = false
    private var cachedHolidayExportDateKey: String = ""
    private var cachedOffDayKeys: [String] = []
    private var cachedMakeupDayKeys: [String] = []

    init() {
        let today = Date()
        self.displayedMonthDate = today
        self.selectedDate = today
        self.todoDraftDate = today

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("CountDown", isDirectory: true)
        let legacyDir = appSupport.appendingPathComponent("CountDownWorkbench", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storageURL = dir.appendingPathComponent("state_v1.json")
        self.preferencesURL = dir.appendingPathComponent("preferences.json")
        migrateLegacyStorageIfNeeded(from: legacyDir, to: dir)

        UNUserNotificationCenter.current().delegate = AppNotificationDelegate.shared
        loadPreferences()
        loadOrSeedDefaultData(referenceToday: today)
        observeWidgetTodoChanges()
        applyWidgetTodoChanges()
        exportWidgetData()
        refreshGridCache()
        startLiveClock()
        requestNotificationPermission()
        rescheduleAllReminders()
        setupAppleSync()
    }

    private func setupAppleSync() {
        SystemEventService.shared.onExternalStoreChanged = { [weak self] in
            self?.triggerAppleSyncNow()
        }
        scheduleAppleSync()
    }

    private func scheduleAppleSync() {
        appleSyncWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.triggerAppleSyncNow()
        }
        appleSyncWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func triggerAppleSyncNow() {
        Task { @MainActor [weak self] in
            guard let self, self.flushStateSave() else { return }
            await SystemEventService.shared.syncAll(
                countdowns: self.countdowns,
                todos: self.todos
            ) { [weak self] delta, snapshotCapturedAt in
                self?.applyRemoteTodoDelta(delta, snapshotCapturedAt: snapshotCapturedAt)
            }
        }
    }

    private func applyRemoteTodoDelta(_ delta: TodoRemoteDelta, snapshotCapturedAt: Date) {
        let merged = TodoLocalDeltaMerger.merge(
            liveTodos: self.todos,
            delta: delta,
            snapshotCapturedAt: snapshotCapturedAt
        )
        let deletedSet = Set(delta.deletedIds)
        for oldTodo in self.todos where deletedSet.contains(oldTodo.id) && oldTodo.updatedAt <= snapshotCapturedAt {
            cancelTodoReminder(for: oldTodo)
            if linkedFocusTodoId == oldTodo.id {
                linkedFocusTodoId = nil
            }
        }
        isApplyingRemoteSync = true
        defer { isApplyingRemoteSync = false }
        withAnimation(.easeInOut(duration: 0.2)) {
            self.todos = merged
        }
        let touchedIds = Set(delta.inserted.map(\.id) + delta.updated.map(\.id))
        for todo in merged where touchedIds.contains(todo.id) {
            scheduleTodoReminder(for: todo)
        }
    }

    private func observeWidgetTodoChanges() {
        DistributedNotificationCenter.default().addObserver(
            forName: WidgetTodoChange.notificationName,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.applyWidgetTodoChanges()
            }
        }
    }

    func applyWidgetTodoChanges() {
        guard canSaveState else { return }
        let pending = WidgetTodoChange.pending()
        guard !pending.isEmpty else { return }
        var updated = todos
        var changedIds = Set<UUID>()
        for (_, change) in pending {
            guard let index = updated.firstIndex(where: { $0.id == change.todoId }),
                  updated[index].updatedAt < change.date else { continue }
            updated[index].isCompleted = change.isCompleted
            updated[index].completedAt = change.isCompleted ? change.date : nil
            updated[index].updatedAt = change.date
            changedIds.insert(change.todoId)
        }
        if !changedIds.isEmpty {
            todos = updated
            for todo in updated where changedIds.contains(todo.id) {
                scheduleTodoReminder(for: todo)
            }
        }
        // 保存成功后才删除操作。保存失败或退出中断时，下次可再次读取。
        guard flushStateSave() else { return }
        for (url, _) in pending {
            try? FileManager.default.removeItem(at: url)
        }
        scheduleWidgetExport()
    }

    // MARK: - 实时秒表与番茄钟驱动
    private func startLiveClock() {
        clockCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] tick in
                guard let self = self else { return }
                let didChangeDay = !Calendar.current.isDate(self.nowDate, inSameDayAs: tick)
                self.nowDate = tick

                // 跨午夜时自动刷新日历网格、重置今日番茄统计、刷新日程并同步桌面小组件
                if didChangeDay {
                    self.invalidateGridCache()
                    self.todayPomodoroCount = 0
                    self.focusTotalMinutesToday = 0
                    self.lastFocusRecordDate = self.todayDateString
                    self.savePreferences()
                    self.exportWidgetData()
                    for event in self.countdowns where event.reminderEnabled {
                        self.scheduleReminders(for: event)
                    }
                    if SystemEventService.shared.isCalendarAuthorized {
                        SystemEventService.shared.fetchSchedules(around: tick)
                    }
                    if SystemEventService.shared.isCalendarSyncEnabled {
                        Task {
                            await SystemEventService.shared.fetchEventsForCurrentMonth(referenceDate: self.displayedMonthDate)
                        }
                    }
                }

                // 专注倒计时驱动（基于 targetEndTime 防休眠绝对校准，向上取整防止跳过 00:01）
                if self.isFocusRunning {
                    if let target = self.targetEndTime {
                        let remaining = max(0, Int(ceil(target.timeIntervalSince(tick))))
                        self.focusRemainingSeconds = remaining
                        if remaining <= 0 {
                            self.handlePhaseCompletion()
                        }
                    } else {
                        // 兼容兜底
                        if self.focusRemainingSeconds > 0 {
                            self.focusRemainingSeconds -= 1
                        } else {
                            self.handlePhaseCompletion()
                        }
                    }
                }
            }
    }

    var currentPhaseTotalSeconds: Int {
        let mins = (currentPomodoroPhase == .focus) ? selectedFocusMinutes : currentPomodoroPhase.defaultMinutes
        return max(1, mins * 60)
    }

    var nextBreakPhase: PomodoroPhase {
        currentCycleIndex >= 4 ? .longBreak : .shortBreak
    }

    var formattedFocusTimer: String {
        let m = focusRemainingSeconds / 60
        let s = focusRemainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var formattedFocusMinutes: String {
        String(format: "%02d", focusRemainingSeconds / 60)
    }

    var formattedFocusSeconds: String {
        String(format: "%02d", focusRemainingSeconds % 60)
    }

    var todayDateString: String {
        LunarCalendarHelper.shortDateFormatter.string(from: Date())
    }

    func toggleFocusTimer() {
        if isFocusRunning {
            // 暂停前同步精确剩余秒数，并清除 targetEndTime
            if let target = targetEndTime {
                focusRemainingSeconds = max(0, Int(ceil(target.timeIntervalSinceNow)))
            }
            isFocusRunning = false
            targetEndTime = nil
        } else {
            // 启动：基于当前剩余秒数计算绝对目标时间
            if focusRemainingSeconds <= 0 {
                focusRemainingSeconds = currentPhaseTotalSeconds
            }
            isFocusRunning = true
            targetEndTime = Date().addingTimeInterval(TimeInterval(focusRemainingSeconds))
            focusCompletedCelebration = false
        }
    }

    func resetFocusTimer(minutes: Int? = nil) {
        let targetM: Int
        if let minutes = minutes {
            currentPomodoroPhase = .focus
            selectedFocusMinutes = minutes
            targetM = minutes
            savePreferences()
        } else {
            targetM = (currentPomodoroPhase == .focus) ? selectedFocusMinutes : currentPomodoroPhase.defaultMinutes
        }
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = false
        focusRemainingSeconds = targetM * 60
    }

    func handlePhaseCompletion() {
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = true
        triggerFocusCompletionAlert()

        if currentPomodoroPhase == .focus {
            todayPomodoroCount += 1
            focusTotalMinutesToday += selectedFocusMinutes
            if let linkedId = linkedFocusTodoId,
               let idx = todos.firstIndex(where: { $0.id == linkedId }) {
                todos[idx].completedPomodoros += 1
            }
            savePreferences()
        }
    }

    func startBreakPhase() {
        if currentCycleIndex >= 4 {
            currentPomodoroPhase = .longBreak
            currentCycleIndex = 1
        } else {
            currentPomodoroPhase = .shortBreak
            currentCycleIndex += 1
        }
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = false
        focusRemainingSeconds = currentPomodoroPhase.defaultMinutes * 60
        toggleFocusTimer()
    }

    func startNextFocusRound(autoStart: Bool = true) {
        if currentPomodoroPhase == .focus && focusCompletedCelebration {
            currentCycleIndex = currentCycleIndex >= 4 ? 1 : (currentCycleIndex + 1)
        }
        currentPomodoroPhase = .focus
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = false
        focusRemainingSeconds = selectedFocusMinutes * 60
        if autoStart {
            toggleFocusTimer()
        }
    }

    func returnToFocusPhase(autoStart: Bool = false) {
        currentPomodoroPhase = .focus
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = false
        focusRemainingSeconds = selectedFocusMinutes * 60
        if autoStart {
            toggleFocusTimer()
        }
    }

    func skipToNextPhase() {
        if currentPomodoroPhase == .focus {
            startBreakPhase()
        } else {
            returnToFocusPhase(autoStart: false)
        }
    }

    func toggleZenMode() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            isZenModeActive.toggle()
        }
    }

    // MARK: - 日历网格缓存生成机制（高性能防重绘）
    func invalidateGridCache() {
        refreshGridCache()
    }

    private func refreshGridCache() {
        self.cachedMonthRows = generateMonthGridInternal()
    }

    private func generateMonthGridInternal() -> [CalendarWeekRow] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // 周一作为第一列
        cal.minimumDaysInFirstWeek = 4

        let comps = cal.dateComponents([.year, .month], from: displayedMonthDate)
        guard let firstOfMonth = cal.date(from: comps),
              let yearVal = comps.year,
              let monthVal = comps.month else { return [] }

        let weekday = cal.component(.weekday, from: firstOfMonth)
        let offsetFromMonday = (weekday + 5) % 7
        guard let gridStartDate = cal.date(byAdding: .day, value: -offsetFromMonday, to: firstOfMonth) else {
            return []
        }

        var rows: [CalendarWeekRow] = []
        for weekIdx in 0..<6 {
            guard let weekStart = cal.date(byAdding: .day, value: weekIdx * 7, to: gridStartDate) else { continue }
            let weekNum = cal.component(.weekOfYear, from: weekStart)
            let weekRowId = "\(yearVal)-M\(monthVal)-W\(weekNum)-\(weekIdx)"
            var days: [CalendarDayItem] = []

            for dayIdx in 0..<7 {
                guard let date = cal.date(byAdding: .day, value: dayIdx, to: weekStart) else { continue }
                let dayNumber = cal.component(.day, from: date)
                let isCurrentMonth = cal.isDate(date, equalTo: firstOfMonth, toGranularity: .month)
                let isToday = cal.isDate(date, inSameDayAs: nowDate)
                let isWeekend = (dayIdx == 5 || dayIdx == 6)

                let solar = LunarCalendarHelper.solarTerm(for: date)
                let lunar = LunarCalendarHelper.shortLunarString(for: date)
                let festival = LunarCalendarHelper.traditionalFestival(for: date)
                let holidayBadge = LunarCalendarHelper.statutoryHolidayBadge(for: date)

                // 落在该日期的倒数日颜色
                let matchingColors = countdowns
                    .filter { cal.isDate($0.nextOccurrenceDate(from: nowDate), inSameDayAs: date) }
                    .map { $0.colorHex }

                // 待办分析
                let dayTodos = todos.filter { $0.dueDate.map { cal.isDate($0, inSameDayAs: date) } ?? false }
                let hasUnfinished = dayTodos.contains { !$0.isCompleted }
                let allDone = !dayTodos.isEmpty && !hasUnfinished

                let dateKey = LunarCalendarHelper.shortDateFormatter.string(from: date)

                days.append(
                    CalendarDayItem(
                        id: dateKey,
                        date: date,
                        dayNumber: dayNumber,
                        isCurrentMonth: isCurrentMonth,
                        isToday: isToday,
                        isWeekend: isWeekend,
                        lunarText: lunar,
                        solarTerm: solar,
                        festival: festival,
                        holidayBadge: holidayBadge,
                        eventColors: Array(matchingColors.prefix(3)),
                        hasUnfinishedTodo: hasUnfinished,
                        allTodosCompleted: allDone
                    )
                )
            }
            rows.append(CalendarWeekRow(id: weekRowId, weekOfYear: weekNum, days: days))
        }
        return rows
    }

    // MARK: - 日历月份切换与跳转
    func changeMonth(by delta: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        if let newMonth = cal.date(byAdding: .month, value: delta, to: displayedMonthDate) {
            withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
                displayedMonthDate = newMonth
            }
        }
    }

    func setYearMonth(year: Int, month: Int) {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        if let target = Calendar.current.date(from: comps) {
            withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
                displayedMonthDate = target
            }
        }
    }

    func jumpToToday() {
        let today = Date()
        withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
            displayedMonthDate = today
            selectedDate = today
        }
    }

    func focusAndPulse(on event: CountdownEvent) {
        let target = event.nextOccurrenceDate(from: nowDate)
        withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
            displayedMonthDate = target
            selectedDate = target
            pulsedDate = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            if self?.pulsedDate == target {
                self?.pulsedDate = nil
            }
        }
    }

    // MARK: - 沙盒联动一键添加
    func prepareAddCountdown(for date: Date) {
        selectedDate = date
        mainTab = .countdown
        addCountdownPreloadedDate = date
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            isAddCountdownViewActive = true
        }
    }

    func prepareAddTodo(for date: Date) {
        selectedDate = date
        todoDraftDate = date
        mainTab = .todo
        if Calendar.current.isDate(date, inSameDayAs: nowDate) {
            todoFilterMode = .today
        } else {
            todoFilterMode = .selectedDay
        }
        shouldFocusTodoInput = true
    }

    func prepareAddSchedule(for date: Date) {
        selectedDate = date
        mainTab = .schedule
        let eventService = SystemEventService.shared
        if eventService.isCalendarAuthorized {
            editingScheduleDraft = CalendarScheduleDraft.newDraft(
                for: date,
                defaultCalendarId: eventService.preferredNewScheduleCalendarId()
            )
        } else {
            Task { @MainActor in
                let granted = await eventService.requestCalendarAccess()
                if granted {
                    self.editingScheduleDraft = CalendarScheduleDraft.newDraft(
                        for: date,
                        defaultCalendarId: eventService.preferredNewScheduleCalendarId()
                    )
                }
            }
        }
    }

    // MARK: - 过滤后的倒数日列表（支持分类、关键字搜索与多维排序）
    var filteredCountdowns: [CountdownEvent] {
        var base: [CountdownEvent]
        switch selectedCategory {
        case .all:
            base = countdowns
        case .pinned:
            base = countdowns.filter { $0.isPinned }
        default:
            base = countdowns.filter { $0.category == selectedCategory }
        }

        let query = countdownSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            base = base.filter {
                $0.title.lowercased().contains(query) ||
                $0.subtitle.lowercased().contains(query)
            }
        }

        switch countdownSortOption {
        case .custom:
            return base
        case .pinnedFirst:
            return base.sorted { a, b in
                if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
                let da = a.daysDifference(from: nowDate)
                let db = b.daysDifference(from: nowDate)
                if da >= 0 && db >= 0 { return da < db }
                if da >= 0 && db < 0 { return true }
                if da < 0 && db >= 0 { return false }
                return abs(da) < abs(db)
            }
        case .daysAsc:
            return base.sorted { a, b in
                let da = a.daysDifference(from: nowDate)
                let db = b.daysDifference(from: nowDate)
                if da >= 0 && db >= 0 { return da < db }
                if da >= 0 && db < 0 { return true }
                if da < 0 && db >= 0 { return false }
                return abs(da) < abs(db)
            }
        case .daysDesc:
            return base.sorted { a, b in
                let da = a.daysDifference(from: nowDate)
                let db = b.daysDifference(from: nowDate)
                return da > db
            }
        case .titleAsc:
            return base.sorted {
                $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
        }
    }

    // 当前视图范围匹配的所有待办
    var scopedTodos: [TodoItem] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: nowDate)
        switch todoFilterMode {
        case .today:
            return todos.filter {
                guard let dueDate = $0.dueDate else { return !$0.isCompleted }
                return cal.isDate(dueDate, inSameDayAs: todayStart) || $0.isOverdue(relativeTo: todayStart)
            }
        case .selectedDay:
            return todos.filter { todo in
                todo.dueDate.map { cal.isDate($0, inSameDayAs: selectedDate) } ?? false
            }
        case .all:
            return todos
        }
    }

    // 排序后的未完成待办（逾期优先 -> 日期由近及远 -> 优先级高到低 -> 设定时间）
    var activeFilteredTodos: [TodoItem] {
        let cal = Calendar.current
        return scopedTodos
            .filter { !$0.isCompleted }
            .sorted { a, b in
                let aOverdue = a.isOverdue(relativeTo: nowDate)
                let bOverdue = b.isOverdue(relativeTo: nowDate)
                if aOverdue != bOverdue { return aOverdue }

                let dayA = cal.startOfDay(for: a.scheduledDate)
                let dayB = cal.startOfDay(for: b.scheduledDate)
                if dayA != dayB { return dayA < dayB }

                if a.priority.sortRank != b.priority.sortRank {
                    return a.priority.sortRank < b.priority.sortRank
                }

                if a.hasSpecificTime != b.hasSpecificTime {
                    return a.hasSpecificTime
                }
                if a.hasSpecificTime && b.hasSpecificTime {
                    let minA = a.reminderTimeHour * 60 + a.reminderTimeMinute
                    let minB = b.reminderTimeHour * 60 + b.reminderTimeMinute
                    if minA != minB { return minA < minB }
                }
                return a.createdAt > b.createdAt
            }
    }

    // 排序后的已完成待办（最近完成在前）
    var completedFilteredTodos: [TodoItem] {
        scopedTodos
            .filter { $0.isCompleted }
            .sorted { a, b in
                let da = a.completedAt ?? a.scheduledDate
                let db = b.completedAt ?? b.scheduledDate
                return da > db
            }
    }

    // 过滤并排序后的完整待办列表
    var filteredTodos: [TodoItem] {
        activeFilteredTodos + completedFilteredTodos
    }

    // 当前视图内的逾期待办数量
    var overdueVisibleTodosCount: Int {
        activeFilteredTodos.filter { $0.isOverdue(relativeTo: nowDate) }.count
    }

    // 全局未完成逾期待办总数（用于标签微标提示）
    var totalOverdueTodosCount: Int {
        todos.filter { $0.isOverdue(relativeTo: nowDate) }.count
    }

    // 当前视图范围的待办完成统计（修复选中日期时仍显示全局比例的问题）
    var todoCompletionStats: (completed: Int, total: Int, ratio: Double) {
        let scope = scopedTodos
        guard !scope.isEmpty else { return (0, 0, 0.0) }
        let completed = scope.filter { $0.isCompleted }.count
        return (completed, scope.count, Double(completed) / Double(scope.count))
    }

    var todoCompletionRatio: Double {
        todoCompletionStats.ratio
    }

    // 菜单栏常驻展示的首选倒数日（支持用户自定义选定或智能优先）
    var primaryMenuBarEvent: CountdownEvent? {
        if let id = userSelectedPrimaryEventId, let matched = countdowns.first(where: { $0.id == id }) {
            return matched
        }
        return filteredCountdowns.first(where: { $0.daysDifference(from: nowDate) >= 0 }) ?? filteredCountdowns.first
    }

    func setPrimaryMenuBarEvent(_ event: CountdownEvent) {
        userSelectedPrimaryEventId = event.id
    }

    func clearPrimaryMenuBarEvent() {
        userSelectedPrimaryEventId = nil
    }

    func formattedMenuBarCustomText(for now: Date) -> String {
        let trimmed = menuBarCustomTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = trimmed.isEmpty ? "{title} {days}d" : menuBarCustomTemplate

        let primary = primaryMenuBarEvent
        let title = primary?.title ?? "CountDown"
        let daysText: String
        if let primary {
            let isElapsed = primary.isElapsedAnniversary(from: now)
            let val = isElapsed ? primary.elapsedAnniversaryDays(from: now) : abs(primary.daysDifference(from: now))
            daysText = "\(val)"
        } else {
            daysText = "0"
        }

        let dateDf = DateFormatter()
        dateDf.locale = Locale(identifier: "zh_CN")
        dateDf.dateFormat = "M月d日"
        let weekdayDf = DateFormatter()
        weekdayDf.locale = Locale(identifier: "zh_CN")
        weekdayDf.dateFormat = "E"

        return template
            .replacingOccurrences(of: "{title}", with: title)
            .replacingOccurrences(of: "{days}", with: daysText)
            .replacingOccurrences(of: "{lunar}", with: LunarCalendarHelper.fullLunarMonthDay(for: now))
            .replacingOccurrences(of: "{date}", with: dateDf.string(from: now))
            .replacingOccurrences(of: "{weekday}", with: weekdayDf.string(from: now))
            .replacingOccurrences(of: "{term}", with: LunarCalendarHelper.solarTerm(for: now) ?? "")
            .trimmingCharacters(in: .whitespaces)
    }

    func moveCountdown(from source: IndexSet, to destination: Int) {
        countdownSortOption = .custom
        countdowns.move(fromOffsets: source, toOffset: destination)
    }

    func moveCountdownUp(_ event: CountdownEvent) {
        guard let idx = countdowns.firstIndex(where: { $0.id == event.id }), idx > 0 else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            countdownSortOption = .custom
            countdowns.swapAt(idx, idx - 1)
        }
    }

    func moveCountdownDown(_ event: CountdownEvent) {
        guard let idx = countdowns.firstIndex(where: { $0.id == event.id }), idx < countdowns.count - 1 else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            countdownSortOption = .custom
            countdowns.swapAt(idx, idx + 1)
        }
    }

    func moveCountdownToTop(_ event: CountdownEvent) {
        guard let idx = countdowns.firstIndex(where: { $0.id == event.id }), idx > 0 else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            countdownSortOption = .custom
            let item = countdowns.remove(at: idx)
            countdowns.insert(item, at: 0)
        }
    }

    func reorderCountdown(draggedId: UUID, targetId: UUID) {
        guard draggedId != targetId,
              let fromIdx = countdowns.firstIndex(where: { $0.id == draggedId }),
              let toIdx = countdowns.firstIndex(where: { $0.id == targetId }) else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            countdownSortOption = .custom
            let item = countdowns.remove(at: fromIdx)
            countdowns.insert(item, at: toIdx)
        }
    }

    // MARK: - 专注番茄钟与待办联动及系统通知
    func startFocus(for todo: TodoItem?, durationMinutes: Int? = nil) {
        if let todo = todo {
            self.linkedFocusTodoId = todo.id
        }
        let m = durationMinutes ?? selectedFocusMinutes
        self.selectedFocusMinutes = m
        self.focusRemainingSeconds = m * 60
        self.currentPomodoroPhase = .focus
        self.focusCompletedCelebration = false
        self.isFocusRunning = true
        self.targetEndTime = Date().addingTimeInterval(TimeInterval(self.focusRemainingSeconds))
        requestNotificationPermission()
    }

    func unlinkFocusTodo() {
        self.linkedFocusTodoId = nil
    }

    func markLinkedFocusTodoCompleted() {
        guard let id = linkedFocusTodoId else { return }
        if let idx = todos.firstIndex(where: { $0.id == id }) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                let now = Date()
                todos[idx].isCompleted = true
                todos[idx].completedAt = now
                todos[idx].updatedAt = now
            }
            cancelTodoReminder(for: todos[idx])
        }
        self.linkedFocusTodoId = nil
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // MARK: - 系统通知调度与倒数/纪念日提醒管理
    func cancelReminders(for event: CountdownEvent) {
        let prefix = "event-\(event.id.uuidString)-"
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let ids = requests.map { $0.identifier }.filter { $0.hasPrefix(prefix) }
            if !ids.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    func scheduleReminders(for event: CountdownEvent) {
        let id = event.id
        let prefix = "event-\(id.uuidString)-"
        let center = UNUserNotificationCenter.current()
        Task { @MainActor [weak self] in
            if event.reminderEnabled {
                guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
            }
            let requests = await center.pendingNotificationRequests()
            guard let self, let latest = self.countdowns.first(where: { $0.id == id }) else { return }
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            if !latest.reminderEnabled {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            } else if event.reminderEnabled {
                center.removePendingNotificationRequests(withIdentifiers: ids)
                self.performScheduling(for: latest)
            }
        }
    }

    private func performScheduling(for event: CountdownEvent) {
        let center = UNUserNotificationCenter.current()
        let cal = Calendar.current
        let now = Date()

        if event.usesMilestoneReminders(from: now) {
            // 纪念日：满百天/整周年达成提醒 + 提前筹备提醒
            let milestones = event.allAnniversaryMilestones(from: now)
            for m in milestones where !m.isCompleted {
                // 1. 里程碑当天达成祝贺提醒
                if event.milestoneReminderEnabled {
                    var comps = cal.dateComponents([.year, .month, .day], from: m.targetDate)
                    comps.hour = event.reminderTimeHour
                    comps.minute = event.reminderTimeMinute
                    if let triggerDate = cal.date(from: comps), triggerDate > now {
                        let content = UNMutableNotificationContent()
                        content.title = "🎉 今天是「\(event.title)」\(m.title)！"
                        content.body = "恭喜！你们在一起已经整整 \(m.title) 了，祝每一个平凡的日子都浪漫生花！"
                        content.sound = .default
                        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                        let req = UNNotificationRequest(
                            identifier: "event-\(event.id.uuidString)-milestone-\(m.targetDays)",
                            content: content,
                            trigger: trigger
                        )
                        center.add(req, withCompletionHandler: nil)
                    }
                }

                // 2. 里程碑提前筹备提醒（如提前 3 天、提前 7 天）
                for adv in event.milestoneAdvanceReminderDays where adv > 0 {
                    if let advDate = cal.date(byAdding: .day, value: -adv, to: m.targetDate) {
                        var advComps = cal.dateComponents([.year, .month, .day], from: advDate)
                        advComps.hour = event.reminderTimeHour
                        advComps.minute = event.reminderTimeMinute
                        if let triggerDate = cal.date(from: advComps), triggerDate > now {
                            let content = UNMutableNotificationContent()
                            content.title = "🎁 筹备提醒：距离「\(event.title)」\(m.title) 还有 \(adv) 天"
                            content.body = "还有 \(adv) 天就迎来【\(m.title)】了，别忘了提前准备礼物或安排约会哦！"
                            content.sound = .default
                            let trigger = UNCalendarNotificationTrigger(dateMatching: advComps, repeats: false)
                            let req = UNNotificationRequest(
                                identifier: "event-\(event.id.uuidString)-adv-\(m.targetDays)-\(adv)",
                                content: content,
                                trigger: trigger
                            )
                            center.add(req, withCompletionHandler: nil)
                        }
                    }
                }
            }
        } else {
            // 普通倒数日：按 advanceReminderDays 提前提醒
            for daysBefore in event.advanceReminderDays {
                if let triggerDate = event.nextStandardReminder(daysBefore: daysBefore, after: now) {
                    let triggerComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate)
                    let content = UNMutableNotificationContent()
                    if daysBefore == 0 {
                        content.title = "🎉 今天是「\(event.title)」！"
                        content.body = "期待已久的日子终于到来：【\(event.title)】！"
                    } else {
                        content.title = "⏳ 距离「\(event.title)」还有 \(daysBefore) 天"
                        content.body = "提前提醒：距离【\(event.title)】还有 \(daysBefore) 天，请做好准备！"
                    }
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
                    let req = UNNotificationRequest(
                        identifier: "event-\(event.id.uuidString)-adv-\(daysBefore)",
                        content: content,
                        trigger: trigger
                    )
                    center.add(req, withCompletionHandler: nil)
                }
            }
        }
    }

    func sendTestNotification(for event: CountdownEvent) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            if event.isElapsedAnniversary(from: Date()) {
                let days = event.elapsedAnniversaryDays(from: Date())
                content.title = "🔔 提醒测试：「\(event.title)」"
                content.body = "通知系统运作正常！当前已累计第 \(days) 天，将在里程碑与提前指定天数准时提醒你。"
            } else {
                let diff = event.daysDifference(from: Date())
                content.title = "🔔 提醒测试：「\(event.title)」"
                content.body = "通知系统运作正常！距离【\(event.title)】还有 \(diff) 天，将在提前指定天数准时提醒你。"
            }
            content.sound = .default
            let req = UNNotificationRequest(identifier: "test-\(UUID().uuidString)", content: content, trigger: nil)
            UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
        }
    }

    func cancelTodoReminder(for item: TodoItem) {
        let id = "todo-\(item.id.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    func scheduleTodoReminder(for item: TodoItem) {
        cancelTodoReminder(for: item)
        guard item.dueDate != nil, item.reminderEnabled, !item.isCompleted else { return }

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let cal = Calendar.current
            var comps = cal.dateComponents([.year, .month, .day], from: item.scheduledDate)
            comps.hour = item.reminderTimeHour
            comps.minute = item.reminderTimeMinute
            guard let triggerDate = cal.date(from: comps), triggerDate > Date() else { return }

            let content = UNMutableNotificationContent()
            content.title = "☑️ 待办提醒：\(item.title)"
            content.body = item.notes.isEmpty
                ? "优先级：\(item.priority.rawValue) · 已到计划时间（\(item.formattedTimeString)）"
                : item.notes
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(
                identifier: "todo-\(item.id.uuidString)",
                content: content,
                trigger: trigger
            )
            center.add(req, withCompletionHandler: nil)
        }
    }

    func rescheduleAllReminders() {
        for evt in countdowns {
            scheduleReminders(for: evt)
        }
        for todo in todos {
            scheduleTodoReminder(for: todo)
        }
    }

    private func triggerFocusCompletionAlert() {
        // 播放系统玻璃清脆完成音效
        if !(NSSound(named: "Glass")?.play() ?? false) {
            NSSound.beep()
        }

        let content = UNMutableNotificationContent()
        if currentPomodoroPhase == .focus {
            content.title = "⏰ 专注番茄钟完成！"
            if let todo = linkedFocusTodo {
                content.body = "恭喜完成对「\(todo.title)」的 \(selectedFocusMinutes) 分钟专注，稍作休息吧！"
            } else {
                content.body = "恭喜完成 \(selectedFocusMinutes) 分钟专注计时，起来走动休息一下吧！"
            }
        } else {
            content.title = "🔔 休息时间结束！"
            content.body = "已充分充电，准备好开始下一个专注番茄了吗？"
        }
        content.sound = .default

        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    // 本年已过百分比
    var yearProgressRatio: Double {
        let cal = Calendar(identifier: .gregorian)
        let year = cal.component(.year, from: nowDate)
        guard let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = cal.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else {
            return 0.836
        }
        return (nowDate.timeIntervalSince(start)) / (end.timeIntervalSince(start))
    }

    // MARK: - 自然语言快捷录入解析
    func parseNaturalLanguageInput(_ input: String) -> (title: String, date: Date?, category: EventCategory) {
        var raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var category: EventCategory = .custom

        // 识别 #工作、#纪念日 等标签
        if raw.contains("#工作") || raw.contains("#DDL") {
            category = .work
            raw = raw.replacingOccurrences(of: "#工作", with: "").replacingOccurrences(of: "#DDL", with: "")
        } else if raw.contains("#纪念日") {
            category = .anniversary
            raw = raw.replacingOccurrences(of: "#纪念日", with: "")
        } else if raw.contains("#节气") {
            category = .solar
            raw = raw.replacingOccurrences(of: "#节气", with: "")
        } else if raw.contains("#节假日") {
            category = .holiday
            raw = raw.replacingOccurrences(of: "#节假日", with: "")
        }

        // 简单日期探测正则匹配（如 12月20日、2026-11-20、11/20 等）
        var detectedDate: Date? = nil
        let cal = Calendar.current
        let currentYear = cal.component(.year, from: nowDate)

        let regexes = [
            #"(\d{4})[-/.年](\d{1,2})[-/.月](\d{1,2})日?"#, // 2026-12-20
            #"(\d{1,2})[月/-](\d{1,2})日?"#                // 12月20日
        ]

        for pattern in regexes {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let nsString = raw as NSString
                if let match = regex.firstMatch(in: raw, range: NSRange(location: 0, length: nsString.length)) {
                    if match.numberOfRanges == 4 {
                        let y = Int(nsString.substring(with: match.range(at: 1))) ?? currentYear
                        let m = Int(nsString.substring(with: match.range(at: 2))) ?? 1
                        let d = Int(nsString.substring(with: match.range(at: 3))) ?? 1
                        detectedDate = cal.date(from: DateComponents(year: y, month: m, day: d))
                    } else if match.numberOfRanges == 3 {
                        let m = Int(nsString.substring(with: match.range(at: 1))) ?? 1
                        let d = Int(nsString.substring(with: match.range(at: 2))) ?? 1
                        var candidate = cal.date(from: DateComponents(year: currentYear, month: m, day: d))
                        if let cand = candidate, cand < cal.startOfDay(for: nowDate) {
                            candidate = cal.date(from: DateComponents(year: currentYear + 1, month: m, day: d))
                        }
                        detectedDate = candidate
                    }
                    raw = regex.stringByReplacingMatches(in: raw, options: [], range: match.range, withTemplate: "")
                    break
                }
            }
        }

        let cleanedTitle = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return (title: cleanedTitle.isEmpty ? input : cleanedTitle, date: detectedDate, category: category)
    }

    // MARK: - 增删改操作
    func addCountdown(
        title: String,
        targetDate: Date,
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
        milestoneAdvanceReminderDays: [Int] = [3]
    ) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月d日"
        let baseSub = isLunar
            ? "农历 \(LunarCalendarHelper.fullLunarMonthDay(for: targetDate))"
            : formatter.string(from: targetDate)
        let sub = repeatRule == .none
            ? baseSub
            : "\(baseSub) · \(repeatRule.rawValue)"

        let newEvent = CountdownEvent(
            title: title,
            subtitle: sub,
            targetDate: targetDate,
            startDate: Calendar.current.date(byAdding: .day, value: -30, to: nowDate) ?? nowDate,
            category: category,
            repeatRule: repeatRule,
            icon: icon,
            colorHex: colorHex,
            isPinned: isPinned,
            includesToday: includesToday,
            isLunar: isLunar,
            reminderEnabled: reminderEnabled,
            advanceReminderDays: advanceReminderDays,
            reminderTimeHour: reminderTimeHour,
            reminderTimeMinute: reminderTimeMinute,
            milestoneReminderEnabled: milestoneReminderEnabled,
            milestoneAdvanceReminderDays: milestoneAdvanceReminderDays
        )
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            countdowns.insert(newEvent, at: 0)
            selectedDate = targetDate
            displayedMonthDate = targetDate
        }
        scheduleReminders(for: newEvent)
    }

    func updateCountdown(_ event: CountdownEvent) {
        if let idx = countdowns.firstIndex(where: { $0.id == event.id }) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                countdowns[idx] = event
            }
            scheduleReminders(for: event)
        }
    }

    func deleteCountdown(_ event: CountdownEvent) {
        cancelReminders(for: event)
        if userSelectedPrimaryEventId == event.id {
            userSelectedPrimaryEventId = nil
        }
        if selectedDetailEventId == event.id {
            selectedDetailEventId = nil
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            countdowns.removeAll { $0.id == event.id }
        }
    }

    func togglePin(_ event: CountdownEvent) {
        guard let idx = countdowns.firstIndex(where: { $0.id == event.id }) else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            countdowns[idx].isPinned.toggle()
        }
    }

    // MARK: - 待办自然语言快捷录入解析（支持 !高 / !中 / 今天 / 明天 / 后天 / 日期 / HH:mm）
    func parseTodoNaturalLanguageInput(
        _ input: String,
        defaultDate: Date,
        defaultPriority: TodoPriority
    ) -> (title: String, date: Date, priority: TodoPriority, hasSpecificTime: Bool, hour: Int, minute: Int) {
        var raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var priority = defaultPriority
        var targetDate = defaultDate
        var hasTime = false
        var hour = 9
        var minute = 0

        let priorityTokens: [(token: String, value: TodoPriority)] = [
            ("!高", .high), ("！高", .high), ("#高优", .high), ("!重要", .high), ("！重要", .high),
            ("!中", .medium), ("！中", .medium), ("#中优", .medium),
            ("!低", .normal), ("！低", .normal), ("!普通", .normal), ("！普通", .normal), ("#普通", .normal)
        ]
        for pair in priorityTokens {
            if raw.contains(pair.token) {
                priority = pair.value
                raw = raw.replacingOccurrences(of: pair.token, with: "")
            }
        }

        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: nowDate)
        if raw.contains("大后天") {
            targetDate = cal.date(byAdding: .day, value: 3, to: todayStart) ?? targetDate
            raw = raw.replacingOccurrences(of: "大后天", with: "")
        } else if raw.contains("后天") {
            targetDate = cal.date(byAdding: .day, value: 2, to: todayStart) ?? targetDate
            raw = raw.replacingOccurrences(of: "后天", with: "")
        } else if raw.contains("明天") {
            targetDate = cal.date(byAdding: .day, value: 1, to: todayStart) ?? targetDate
            raw = raw.replacingOccurrences(of: "明天", with: "")
        } else if raw.contains("今天") {
            targetDate = todayStart
            raw = raw.replacingOccurrences(of: "今天", with: "")
        } else if let weekdayRegex = try? NSRegularExpression(pattern: #"(下|本)?(?:周|礼拜|星期)([一二三四五六日天])"#),
                  let match = weekdayRegex.firstMatch(in: raw, range: NSRange(location: 0, length: (raw as NSString).length)) {
            let ns = raw as NSString
            let prefixRange = match.range(at: 1)
            let prefix = prefixRange.location != NSNotFound ? ns.substring(with: prefixRange) : ""
            let dayChar = ns.substring(with: match.range(at: 2))
            let weekdayMap: [String: Int] = ["日": 1, "天": 1, "一": 2, "二": 3, "三": 4, "四": 5, "五": 6, "六": 7]
            if let desiredWeekday = weekdayMap[dayChar] {
                let currentWeekday = cal.component(.weekday, from: todayStart)
                // 转为周一=0 .. 周日=6
                let curMonIdx = (currentWeekday + 5) % 7
                let targetMonIdx = (desiredWeekday + 5) % 7
                var delta = targetMonIdx - curMonIdx
                if prefix == "下" {
                    delta += 7
                } else if prefix.isEmpty && delta < 0 {
                    delta += 7
                }
                targetDate = cal.date(byAdding: .day, value: delta, to: todayStart) ?? targetDate
            }
            raw = weekdayRegex.stringByReplacingMatches(in: raw, options: [], range: match.range, withTemplate: "")
        } else {
            let currentYear = cal.component(.year, from: nowDate)
            let dateRegexes = [
                #"(\d{4})[-/.年](\d{1,2})[-/.月](\d{1,2})日?"#,
                #"(\d{1,2})[月/](\d{1,2})日?"#
            ]
            for pattern in dateRegexes {
                if let regex = try? NSRegularExpression(pattern: pattern) {
                    let ns = raw as NSString
                    if let match = regex.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) {
                        if match.numberOfRanges == 4 {
                            let y = Int(ns.substring(with: match.range(at: 1))) ?? currentYear
                            let m = Int(ns.substring(with: match.range(at: 2))) ?? 1
                            let d = Int(ns.substring(with: match.range(at: 3))) ?? 1
                            if let parsed = cal.date(from: DateComponents(year: y, month: m, day: d)) {
                                targetDate = parsed
                            }
                        } else if match.numberOfRanges == 3 {
                            let m = Int(ns.substring(with: match.range(at: 1))) ?? 1
                            let d = Int(ns.substring(with: match.range(at: 2))) ?? 1
                            var cand = cal.date(from: DateComponents(year: currentYear, month: m, day: d))
                            if let c = cand, c < todayStart {
                                cand = cal.date(from: DateComponents(year: currentYear + 1, month: m, day: d))
                            }
                            if let parsed = cand {
                                targetDate = parsed
                            }
                        }
                        raw = regex.stringByReplacingMatches(in: raw, options: [], range: match.range, withTemplate: "")
                        break
                    }
                }
            }
        }

        // 探测 HH:mm 时间点（如 14:30 或 9:00）
        if let timeRegex = try? NSRegularExpression(pattern: #"\b([01]?\d|2[0-3]):([0-5]\d)\b"#) {
            let ns = raw as NSString
            if let match = timeRegex.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)),
               match.numberOfRanges == 3 {
                hour = Int(ns.substring(with: match.range(at: 1))) ?? 9
                minute = Int(ns.substring(with: match.range(at: 2))) ?? 0
                hasTime = true
                raw = timeRegex.stringByReplacingMatches(in: raw, options: [], range: match.range, withTemplate: "")
            }
        }

        let cleaned = raw
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (
            title: cleaned.isEmpty ? input.trimmingCharacters(in: .whitespacesAndNewlines) : cleaned,
            date: targetDate,
            priority: priority,
            hasSpecificTime: hasTime,
            hour: hour,
            minute: minute
        )
    }

    func addTodo(
        title: String,
        priority: TodoPriority = .normal,
        scheduledDate: Date? = nil,
        hasSpecificTime: Bool = false,
        reminderTimeHour: Int = 9,
        reminderTimeMinute: Int = 0,
        reminderEnabled: Bool = false,
        notes: String = ""
    ) {
        let targetDate = scheduledDate ?? todoDraftDate
        let item = TodoItem(
            title: title,
            scheduledDate: targetDate,
            timeTag: TodoItem.buildStaticTimeTag(
                date: targetDate,
                priority: priority,
                hasSpecificTime: hasSpecificTime,
                hour: reminderTimeHour,
                minute: reminderTimeMinute
            ),
            isCompleted: false,
            priority: priority,
            priorityColorHex: priority.colorHex,
            notes: notes,
            hasSpecificTime: hasSpecificTime,
            reminderTimeHour: reminderTimeHour,
            reminderTimeMinute: reminderTimeMinute,
            reminderEnabled: reminderEnabled || hasSpecificTime
        )
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            todos.insert(item, at: 0)
        }
        scheduleTodoReminder(for: item)
    }

    func updateTodo(_ updated: TodoItem) {
        guard let idx = todos.firstIndex(where: { $0.id == updated.id }) else { return }
        var normalized = updated
        normalized.priorityColorHex = updated.priority.colorHex
        normalized.updatedAt = Date()
        normalized.timeTag = updated.dueDate == nil ? "无截止日期" : TodoItem.buildStaticTimeTag(
            date: updated.scheduledDate,
            priority: updated.priority,
            hasSpecificTime: updated.hasSpecificTime,
            hour: updated.reminderTimeHour,
            minute: updated.reminderTimeMinute
        )
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            todos[idx] = normalized
        }
        scheduleTodoReminder(for: normalized)
    }

    func toggleTodo(_ item: TodoItem) {
        guard let idx = todos.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            todos[idx].isCompleted.toggle()
            let now = Date()
            todos[idx].completedAt = todos[idx].isCompleted ? now : nil
            todos[idx].updatedAt = now
        }
        scheduleTodoReminder(for: todos[idx])
    }

    func rescheduleTodo(_ item: TodoItem, to newDate: Date) {
        guard let idx = todos.firstIndex(where: { $0.id == item.id }) else { return }
        var updated = todos[idx]
        updated.scheduledDate = newDate
        updated.hasDueDate = true
        updated.updatedAt = Date()
        updated.timeTag = TodoItem.buildStaticTimeTag(
            date: newDate,
            priority: updated.priority,
            hasSpecificTime: updated.hasSpecificTime,
            hour: updated.reminderTimeHour,
            minute: updated.reminderTimeMinute
        )
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            todos[idx] = updated
        }
        scheduleTodoReminder(for: updated)
    }

    func rescheduleAllOverdueToToday() {
        let today = Calendar.current.startOfDay(for: nowDate)
        let now = Date()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            for idx in todos.indices where todos[idx].isOverdue(relativeTo: nowDate) {
                todos[idx].scheduledDate = today
                todos[idx].updatedAt = now
                todos[idx].timeTag = TodoItem.buildStaticTimeTag(
                    date: today,
                    priority: todos[idx].priority,
                    hasSpecificTime: todos[idx].hasSpecificTime,
                    hour: todos[idx].reminderTimeHour,
                    minute: todos[idx].reminderTimeMinute
                )
            }
        }
        for todo in todos where Calendar.current.isDate(todo.scheduledDate, inSameDayAs: today) {
            scheduleTodoReminder(for: todo)
        }
    }

    func clearCompletedTodos() {
        let idsToClear = Set(completedFilteredTodos.map { $0.id })
        guard !idsToClear.isEmpty else { return }
        for todo in todos where idsToClear.contains(todo.id) {
            cancelTodoReminder(for: todo)
            if linkedFocusTodoId == todo.id {
                linkedFocusTodoId = nil
            }
        }
        withAnimation(.easeInOut(duration: 0.22)) {
            todos.removeAll { idsToClear.contains($0.id) }
        }
    }

    func focusCalendarOnTodo(_ item: TodoItem) {
        let target = item.scheduledDate
        withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
            displayedMonthDate = target
            selectedDate = target
            pulsedDate = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            if self?.pulsedDate == target {
                self?.pulsedDate = nil
            }
        }
    }

    func deleteTodo(_ item: TodoItem) {
        cancelTodoReminder(for: item)
        if linkedFocusTodoId == item.id {
            linkedFocusTodoId = nil
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            todos.removeAll { $0.id == item.id }
        }
    }

    // MARK: - 持久化存储与偏好管理
    private struct PersistedBundle: Codable {
        var countdowns: [CountdownEvent]
        var todos: [TodoItem]
    }

    private struct UserPreferences: Codable {
        var isDarkMode: Bool
        var appDesignStyle: AppDesignStyle?
        var showWeekNumbers: Bool
        var showWorkdaysOnly: Bool
        var isWindowPinnedOnTop: Bool
        var selectedCategory: EventCategory
        var zenClockSkin: ZenClockSkin?
        var zenClockTheme: ZenClockTheme?
        var menuBarTitleStyle: MenuBarTitleStyle?
        var menuBarCustomTemplate: String?
        var menuBarShowIcon: Bool?
        var menuBarUseShortUnit: Bool?
        var userSelectedPrimaryEventId: UUID?
        var selectedFocusMinutes: Int?
        var todayPomodoroCount: Int?
        var focusTotalMinutesToday: Int?
        var lastFocusRecordDate: String?
    }

    private func migrateLegacyStorageIfNeeded(from legacyDir: URL, to targetDir: URL) {
        let fm = FileManager.default
        let ledger = targetDir.appendingPathComponent("apple_sync_ledger.json")
        for fileName in ["state_v1.json", "preferences.json"] {
            // 已有同步账本时，旧目录中的状态可能只是过期副本。
            if fileName == "state_v1.json", fm.fileExists(atPath: ledger.path) { continue }
            let legacyFile = legacyDir.appendingPathComponent(fileName)
            let targetFile = targetDir.appendingPathComponent(fileName)
            if !fm.fileExists(atPath: targetFile.path) && fm.fileExists(atPath: legacyFile.path) {
                do {
                    try fm.copyItem(at: legacyFile, to: targetFile)
                } catch {
                    NSLog("[CountDown] 迁移旧存储文件 %@ 失败: %@", fileName, error.localizedDescription)
                }
            }
        }
    }

    private func scheduleStateSave() {
        guard canSaveState else { return }
        stateNeedsSave = true
        stateSaveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            _ = self?.flushStateSave()
        }
        stateSaveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        scheduleWidgetExport()
    }

    @discardableResult
    func flushStateSave() -> Bool {
        guard canSaveState else { return false }
        stateSaveWorkItem?.cancel()
        stateSaveWorkItem = nil
        guard stateNeedsSave else { return true }
        do {
            let bundle = PersistedBundle(countdowns: countdowns, todos: todos)
            let data = try JSONEncoder().encode(bundle)
            try data.write(to: storageURL, options: .atomic)
            stateNeedsSave = false
            if stateStorageError != nil { stateStorageError = nil }
            return true
        } catch {
            stateStorageError = "无法保存本地数据，苹果日历与提醒事项同步已暂停。\n\(error.localizedDescription)"
            return false
        }
    }

    private func scheduleWidgetExport() {
        widgetExportWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.exportWidgetData()
        }
        widgetExportWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    // MARK: - 桌面小组件深链跳转处理 (countdown://event/<id> | todo | date/<yyyy-MM-dd>)
    func openFromDeepLink(_ url: URL) {
        let host = url.host?.lowercased() ?? ""
        let pathParts = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "event":
            if let idStr = pathParts.first,
               let uuid = UUID(uuidString: idStr),
               let event = countdowns.first(where: { $0.id == uuid }) {
                mainTab = .countdown
                selectedCategory = .all
                focusAndPulse(on: event)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    selectedDetailEventId = event.id
                }
            }
        case "todo":
            mainTab = .todo
            todoFilterMode = .today
            jumpToToday()
        case "date":
            if let dateStr = pathParts.first,
               let parsed = LunarCalendarHelper.shortDateFormatter.date(from: dateStr) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                    displayedMonthDate = parsed
                    selectedDate = parsed
                    pulsedDate = parsed
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                    if self?.pulsedDate == parsed {
                        self?.pulsedDate = nil
                    }
                }
            }
        default:
            break
        }
    }

    // MARK: - 导出 macOS 桌面小组件共享数据
    func exportWidgetData() {
        guard canSaveState else { return }
        let today = Date()
        let cal = Calendar(identifier: .gregorian)
        let todayDateStr = LunarCalendarHelper.monthDayWeekdayFormatter.string(from: today)
        let lunarMonthDay = LunarCalendarHelper.fullLunarMonthDay(for: today)
        let solar = LunarCalendarHelper.solarTerm(for: today)
        let todayLunarStr = solar != nil ? "\(lunarMonthDay) · \(solar!)" : lunarMonthDay

        let sorted = countdowns.sorted { a, b in
            if a.isPinned != b.isPinned {
                return a.isPinned && !b.isPinned
            }
            let diffA = a.daysDifference(from: today)
            let diffB = b.daysDifference(from: today)
            if (diffA >= 0) != (diffB >= 0) {
                return diffA >= 0
            }
            return abs(diffA) < abs(diffB)
        }

        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy年MM月dd日"

        let items: [WidgetEventItem] = sorted.prefix(12).map { evt in
            let days = evt.daysDifference(from: today)
            let working = showWorkdaysOnly ? evt.workingDaysDifference(from: today) : nil
            let targetStr = df.string(from: evt.nextOccurrenceDate(from: today))

            return WidgetEventItem(
                id: evt.id.uuidString,
                title: evt.title,
                subtitle: evt.displaySubtitle(from: today),
                targetDateString: targetStr,
                targetDate: evt.targetDate,
                startDate: evt.startDate,
                repeatRuleRaw: evt.repeatRule.rawValue,
                isElapsedAnniversary: evt.isElapsedAnniversary(from: today),
                includesToday: evt.includesToday,
                isLunar: evt.isLunar,
                daysRemaining: days,
                isPast: days < 0,
                categoryName: evt.category.rawValue,
                colorHex: evt.colorHex,
                iconName: evt.icon,
                workingDays: working,
                isPinned: evt.isPinned
            )
        }

        // 导出今日、逾期未完成及近期未完成待办（供桌面直接勾选与日历角标显示）
        let todayStart = cal.startOfDay(for: today)
        let sortedTodos = todos.sorted { a, b in
            let aToday = cal.isDate(a.scheduledDate, inSameDayAs: todayStart)
            let bToday = cal.isDate(b.scheduledDate, inSameDayAs: todayStart)
            let aOverdue = a.isOverdue(relativeTo: today)
            let bOverdue = b.isOverdue(relativeTo: today)
            if aToday != bToday { return aToday }
            if aOverdue != bOverdue { return aOverdue }
            if a.isCompleted != b.isCompleted { return !a.isCompleted }
            if a.priority.sortRank != b.priority.sortRank { return a.priority.sortRank < b.priority.sortRank }
            return a.scheduledDate < b.scheduledDate
        }
        let widgetTodos: [WidgetTodoItem] = sortedTodos.prefix(16).map { todo in
            WidgetTodoItem(
                id: todo.id.uuidString,
                title: todo.title,
                scheduledDate: todo.scheduledDate,
                hasDueDate: todo.dueDate != nil,
                timeTag: todo.dueDate == nil ? "无截止日期" : todo.timeTag,
                isCompleted: todo.isCompleted,
                priorityColorHex: todo.priorityColorHex,
                priorityRank: todo.priority.sortRank
            )
        }

        // 导出未来一年及近月法定休假/调休补班日期键（按日缓存，避免每次勾选待办重复计算 386 天）
        let holidayCacheKey = WidgetCalendarMath.shortDateKey(for: todayStart)
        if cachedHolidayExportDateKey != holidayCacheKey {
            var offKeys: [String] = []
            var makeupKeys: [String] = []
            for offset in -15...370 {
                if let d = cal.date(byAdding: .day, value: offset, to: todayStart),
                   let badge = LunarCalendarHelper.statutoryHolidayBadge(for: d) {
                    let key = WidgetCalendarMath.shortDateKey(for: d)
                    if badge.isRest {
                        offKeys.append(key)
                    } else {
                        makeupKeys.append(key)
                    }
                }
            }
            cachedOffDayKeys = offKeys
            cachedMakeupDayKeys = makeupKeys
            cachedHolidayExportDateKey = holidayCacheKey
        }

        let payload = WidgetDataPayload(
            lastUpdated: today,
            todayDateString: todayDateStr,
            todayLunarString: todayLunarStr,
            showWorkdaysOnly: showWorkdaysOnly,
            events: items,
            todos: widgetTodos,
            offDayKeys: cachedOffDayKeys,
            makeupDayKeys: cachedMakeupDayKeys,
            visualStyleRaw: appDesignStyle.rawValue
        )

        if let data = try? JSONEncoder().encode(payload) {
            let urls = WidgetCalendarMath.widgetDataURLs()
            widgetExportQueue.async {
                for url in urls {
                    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try? data.write(to: url, options: .atomic)
                }
                DispatchQueue.main.async {
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
        } else {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func savePreferences() {
        guard !isLoadingPreferences else { return }
        let pref = UserPreferences(
            isDarkMode: isDarkMode,
            appDesignStyle: appDesignStyle,
            showWeekNumbers: showWeekNumbers,
            showWorkdaysOnly: showWorkdaysOnly,
            isWindowPinnedOnTop: isWindowPinnedOnTop,
            selectedCategory: selectedCategory,
            zenClockSkin: zenClockSkin,
            zenClockTheme: zenClockTheme,
            menuBarTitleStyle: menuBarTitleStyle,
            menuBarCustomTemplate: menuBarCustomTemplate,
            menuBarShowIcon: menuBarShowIcon,
            menuBarUseShortUnit: menuBarUseShortUnit,
            userSelectedPrimaryEventId: userSelectedPrimaryEventId,
            selectedFocusMinutes: selectedFocusMinutes,
            todayPomodoroCount: todayPomodoroCount,
            focusTotalMinutesToday: focusTotalMinutesToday,
            lastFocusRecordDate: lastFocusRecordDate.isEmpty ? todayDateString : lastFocusRecordDate
        )
        do {
            let data = try JSONEncoder().encode(pref)
            try data.write(to: preferencesURL, options: .atomic)
        } catch {
            NSLog("[CountDown] 保存偏好设置失败: %@", error.localizedDescription)
        }
    }

    private func loadPreferences() {
        isLoadingPreferences = true
        defer { isLoadingPreferences = false }
        if let data = try? Data(contentsOf: preferencesURL),
           let pref = try? JSONDecoder().decode(UserPreferences.self, from: data) {
            self.isDarkMode = pref.isDarkMode
            if let style = pref.appDesignStyle {
                self.appDesignStyle = style
            }
            self.showWeekNumbers = pref.showWeekNumbers
            self.showWorkdaysOnly = pref.showWorkdaysOnly
            self.isWindowPinnedOnTop = pref.isWindowPinnedOnTop
            self.selectedCategory = pref.selectedCategory
            if let skin = pref.zenClockSkin {
                self.zenClockSkin = skin
            }
            if let theme = pref.zenClockTheme {
                self.zenClockTheme = theme
            }
            if let style = pref.menuBarTitleStyle {
                self.menuBarTitleStyle = style
            }
            if let tpl = pref.menuBarCustomTemplate {
                self.menuBarCustomTemplate = tpl
            }
            if let showIcon = pref.menuBarShowIcon {
                self.menuBarShowIcon = showIcon
            }
            if let shortUnit = pref.menuBarUseShortUnit {
                self.menuBarUseShortUnit = shortUnit
            }
            if let primaryId = pref.userSelectedPrimaryEventId {
                self.userSelectedPrimaryEventId = primaryId
            }
            if let mins = pref.selectedFocusMinutes, mins > 0 {
                self.selectedFocusMinutes = mins
                self.focusRemainingSeconds = mins * 60
            }
            let todayStr = todayDateString
            if pref.lastFocusRecordDate == todayStr {
                self.todayPomodoroCount = pref.todayPomodoroCount ?? 0
                self.focusTotalMinutesToday = pref.focusTotalMinutesToday ?? 0
                self.lastFocusRecordDate = todayStr
            } else {
                self.todayPomodoroCount = 0
                self.focusTotalMinutesToday = 0
                self.lastFocusRecordDate = todayStr
            }
        } else {
            self.lastFocusRecordDate = todayDateString
        }
    }

    private func loadOrSeedDefaultData(referenceToday: Date) {
        do {
            let data = try Data(contentsOf: storageURL)
            let decoded = try JSONDecoder().decode(PersistedBundle.self, from: data)
            countdowns = decoded.countdowns
            todos = decoded.todos
            stateSaveWorkItem?.cancel()
            stateSaveWorkItem = nil
            stateNeedsSave = false
            return
        } catch {
            let error = error as NSError
            let fm = FileManager.default
            let dir = storageURL.deletingLastPathComponent()
            let ledger = dir.appendingPathComponent("apple_sync_ledger.json")
            let legacyState = dir.deletingLastPathComponent()
                .appendingPathComponent("CountDownWorkbench/state_v1.json")
            let isMissing = error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError
            guard isMissing, !fm.fileExists(atPath: ledger.path), !fm.fileExists(atPath: legacyState.path) else {
                canSaveState = false
                stateStorageError = "无法读取本地数据，保存和苹果同步已暂停。请恢复有效的数据文件后重新启动。\n\(storageURL.path)"
                NSLog("[CountDown] 读取 state_v1.json 失败: %@", error.localizedDescription)
                return
            }
        }

        let cal = Calendar(identifier: .gregorian)
        let year = cal.component(.year, from: referenceToday)
        let lidongDate = cal.date(from: DateComponents(year: year, month: 11, day: 7)) ?? referenceToday
        let cisDate = cal.date(from: DateComponents(year: year, month: 11, day: 13)) ?? referenceToday
        let momBirthday = cal.date(from: DateComponents(year: year, month: 11, day: 14)) ?? referenceToday
        let xiaoxueDate = cal.date(from: DateComponents(year: year, month: 11, day: 22)) ?? referenceToday
        let loveStart = cal.date(byAdding: .day, value: -518, to: referenceToday) ?? referenceToday
        let startAnchor = cal.date(byAdding: .day, value: -25, to: referenceToday) ?? referenceToday

        self.countdowns = [
            CountdownEvent(
                title: "立冬",
                subtitle: "节气 · 11月7日",
                targetDate: lidongDate,
                startDate: startAnchor,
                category: .solar,
                repeatRule: .yearly,
                icon: "leaf.fill",
                colorHex: "#3D6373",
                isPinned: true
            ),
            CountdownEvent(
                title: "AS1 of CIS",
                subtitle: "\(year)年11月13日",
                targetDate: cisDate,
                startDate: startAnchor,
                category: .work,
                repeatRule: .none,
                icon: "heart.fill",
                colorHex: "#B85D3B",
                isPinned: true
            ),
            CountdownEvent(
                title: "妈妈生日 (农历十月初六)",
                subtitle: "\(year)年11月14日 · 农历每年重复",
                targetDate: momBirthday,
                startDate: startAnchor,
                category: .anniversary,
                repeatRule: .lunarYearly,
                icon: "gift.fill",
                colorHex: "#7A637A"
            ),
            CountdownEvent(
                title: "小雪",
                subtitle: "节气 · 11月22日",
                targetDate: xiaoxueDate,
                startDate: startAnchor,
                category: .solar,
                repeatRule: .yearly,
                icon: "snowflake",
                colorHex: "#3D6373"
            ),
            CountdownEvent(
                title: "在一起纪念日",
                subtitle: "始于 2025-06-02",
                targetDate: loveStart,
                startDate: loveStart,
                category: .anniversary,
                repeatRule: .none,
                icon: "sparkles",
                colorHex: "#5C8A6D",
                includesToday: true
            )
        ]

        self.todos = [
            TodoItem(title: "完成 AS1 of CIS 关键模块推导与验证", scheduledDate: referenceToday, timeTag: "今天 14:00 · 高优", isCompleted: false, priority: .high, priorityColorHex: "#B85D3B"),
            TodoItem(title: "体验 CountDown 暖纸书卷日历与海报分享", scheduledDate: referenceToday, timeTag: "今天 16:00", isCompleted: true, priority: .normal, priorityColorHex: "#3D6373"),
            TodoItem(title: "准备周末立冬聚餐食材清单", scheduledDate: lidongDate, timeTag: "11月7日 · 中优", isCompleted: false, priority: .medium, priorityColorHex: "#C68B3E")
        ]
    }
}
