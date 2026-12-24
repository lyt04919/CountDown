import Foundation
import EventKit
import Combine
import AppKit

// MARK: - 可选系统日历 / 提醒列表描述
struct CalendarContainerOption: Identifiable, Hashable {
    let id: String
    let title: String
    let sourceTitle: String
    let isICloud: Bool
    var colorHex: String = "#3D6373"
    var allowsModifications: Bool = true
}

// MARK: - 苹果日历与提醒事项同步服务 (EventKit 双向网关)
@MainActor
final class SystemEventService: ObservableObject {
    static let shared = SystemEventService()

    private let eventStore = EKEventStore()
    private let ledgerStore = AppleSyncLedgerStore()
    private let prefsURL: URL

    private struct SyncPreferences: Codable {
        var syncCountdownsToCalendar: Bool
        var syncTodosToReminders: Bool
        var showExternalCalendarDots: Bool
        var targetCalendarId: String?
        var targetReminderListId: String?
        var hiddenScheduleCalendarIds: [String]
        var defaultScheduleCalendarId: String?

        init(
            syncCountdownsToCalendar: Bool,
            syncTodosToReminders: Bool,
            showExternalCalendarDots: Bool,
            targetCalendarId: String?,
            targetReminderListId: String?,
            hiddenScheduleCalendarIds: [String] = [],
            defaultScheduleCalendarId: String? = nil
        ) {
            self.syncCountdownsToCalendar = syncCountdownsToCalendar
            self.syncTodosToReminders = syncTodosToReminders
            self.showExternalCalendarDots = showExternalCalendarDots
            self.targetCalendarId = targetCalendarId
            self.targetReminderListId = targetReminderListId
            self.hiddenScheduleCalendarIds = hiddenScheduleCalendarIds
            self.defaultScheduleCalendarId = defaultScheduleCalendarId
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.syncCountdownsToCalendar = try c.decodeIfPresent(Bool.self, forKey: .syncCountdownsToCalendar) ?? false
            self.syncTodosToReminders = try c.decodeIfPresent(Bool.self, forKey: .syncTodosToReminders) ?? false
            self.showExternalCalendarDots = try c.decodeIfPresent(Bool.self, forKey: .showExternalCalendarDots) ?? false
            self.targetCalendarId = try c.decodeIfPresent(String.self, forKey: .targetCalendarId)
            self.targetReminderListId = try c.decodeIfPresent(String.self, forKey: .targetReminderListId)
            self.hiddenScheduleCalendarIds = try c.decodeIfPresent([String].self, forKey: .hiddenScheduleCalendarIds) ?? []
            self.defaultScheduleCalendarId = try c.decodeIfPresent(String.self, forKey: .defaultScheduleCalendarId)
        }
    }

    // 权限与状态
    @Published var isCalendarAuthorized: Bool = false
    @Published var isRemindersAuthorized: Bool = false
    @Published var calendarEventsByDate: [String: [String]] = [:] // yyyy-MM-dd -> [Title]
    @Published var scheduleEventsByDate: [String: [CalendarScheduleItem]] = [:] // yyyy-MM-dd -> [CalendarScheduleItem]
    @Published var lastSyncTime: Date? = nil
    @Published var lastSyncError: String? = nil
    @Published var isSyncing: Bool = false

    // 持久化开关
    @Published var syncCountdownsToCalendar: Bool = false {
        didSet { savePrefs() }
    }
    @Published var syncTodosToReminders: Bool = false {
        didSet { savePrefs() }
    }
    @Published var showExternalCalendarDots: Bool = false {
        didSet {
            isCalendarSyncEnabled = isCalendarAuthorized && showExternalCalendarDots
            savePrefs()
        }
    }
    @Published var hiddenScheduleCalendarIds: Set<String> = [] {
        didSet { savePrefs() }
    }
    @Published var defaultScheduleCalendarId: String? = nil {
        didSet { savePrefs() }
    }

    // 兼容 LeftCalendarPane 现有读取逻辑
    @Published var isCalendarSyncEnabled: Bool = false

    // 目标容器
    @Published var targetCalendarId: String? = nil {
        didSet { savePrefs() }
    }
    @Published var targetReminderListId: String? = nil {
        didSet { savePrefs() }
    }
    @Published var allEventCalendars: [CalendarContainerOption] = []
    @Published var availableCalendars: [CalendarContainerOption] = []
    @Published var availableReminderLists: [CalendarContainerOption] = []

    // 外部变更回调（由 WorkbenchStore 绑定）
    var onExternalStoreChanged: (() -> Void)?

    private var isApplyingSync: Bool = false
    private var lastLocalCommitAt: Date = .distantPast
    private let selfEchoSuppressionWindow: TimeInterval = 2.0
    private var storeChangeObserver: NSObjectProtocol?
    private var externalDebounceTask: Task<Void, Never>?
    private var lastScheduleReferenceDate: Date = Date()

    var isAuthorized: Bool { isCalendarAuthorized }

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        let dir = base.appendingPathComponent("CountDown", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.prefsURL = dir.appendingPathComponent("apple_sync_prefs.json")

        loadPrefs()
        checkAuthorization()
        refreshContainers()
        if isCalendarAuthorized {
            fetchSchedules(around: Date())
        }
        observeEventStoreChanges()
    }

    deinit {
        if let observer = storeChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func checkAuthorization() {
        let calStatus = EKEventStore.authorizationStatus(for: .event)
        let remStatus = EKEventStore.authorizationStatus(for: .reminder)
        if #available(macOS 14.0, *) {
            isCalendarAuthorized = (calStatus == .fullAccess)
            isRemindersAuthorized = (remStatus == .fullAccess)
        } else {
            isCalendarAuthorized = (calStatus == .authorized)
            isRemindersAuthorized = (remStatus == .authorized)
        }
        isCalendarSyncEnabled = isCalendarAuthorized && showExternalCalendarDots
    }

    // MARK: - 权限申请
    func requestAccess() async -> Bool {
        await requestCalendarAccess()
    }

    func requestCalendarAccess() async -> Bool {
        do {
            let granted: Bool
            if #available(macOS 14.0, *) {
                granted = try await eventStore.requestFullAccessToEvents()
            } else {
                granted = try await withCheckedThrowingContinuation { cont in
                    eventStore.requestAccess(to: .event) { ok, err in
                        if let err { cont.resume(throwing: err) } else { cont.resume(returning: ok) }
                    }
                }
            }
            isCalendarAuthorized = granted
            isCalendarSyncEnabled = granted && showExternalCalendarDots
            if granted {
                refreshContainers()
                fetchSchedules(around: lastScheduleReferenceDate)
                await fetchEventsForCurrentMonth()
            }
            return granted
        } catch {
            lastSyncError = "日历权限申请失败：\(error.localizedDescription)"
            return false
        }
    }

    func requestRemindersAccess() async -> Bool {
        do {
            let granted: Bool
            if #available(macOS 14.0, *) {
                granted = try await eventStore.requestFullAccessToReminders()
            } else {
                granted = try await withCheckedThrowingContinuation { cont in
                    eventStore.requestAccess(to: .reminder) { ok, err in
                        if let err { cont.resume(throwing: err) } else { cont.resume(returning: ok) }
                    }
                }
            }
            isRemindersAuthorized = granted
            if granted {
                refreshContainers()
            }
            return granted
        } catch {
            lastSyncError = "提醒事项权限申请失败：\(error.localizedDescription)"
            return false
        }
    }

    func openSystemPrivacySettings(for type: EKEntityType) {
        let urlString = type == .event
            ? "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"
            : "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders"
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 容器管理
    private static func hexString(from cgColor: CGColor?) -> String {
        guard let cgColor,
              let nsColor = NSColor(cgColor: cgColor)?.usingColorSpace(.sRGB) else {
            return "#3D6373"
        }
        let r = Int(round(nsColor.redComponent * 255))
        let g = Int(round(nsColor.greenComponent * 255))
        let b = Int(round(nsColor.blueComponent * 255))
        return String(format: "#%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }

    func refreshContainers() {
        if isCalendarAuthorized {
            let mapped = eventStore.calendars(for: .event)
                .map { cal in
                    CalendarContainerOption(
                        id: cal.calendarIdentifier,
                        title: cal.title,
                        sourceTitle: cal.source.title,
                        isICloud: cal.source.sourceType == .calDAV && cal.source.title.localizedCaseInsensitiveContains("icloud"),
                        colorHex: Self.hexString(from: cal.cgColor),
                        allowsModifications: cal.allowsContentModifications
                    )
                }
                .sorted { ($0.isICloud ? 0 : 1, $0.title) < ($1.isICloud ? 0 : 1, $1.title) }
            allEventCalendars = mapped
            availableCalendars = mapped.filter { $0.allowsModifications }
        } else {
            allEventCalendars = []
            availableCalendars = []
        }

        if isRemindersAuthorized {
            availableReminderLists = eventStore.calendars(for: .reminder)
                .filter { $0.allowsContentModifications }
                .map { cal in
                    CalendarContainerOption(
                        id: cal.calendarIdentifier,
                        title: cal.title,
                        sourceTitle: cal.source.title,
                        isICloud: cal.source.sourceType == .calDAV && cal.source.title.localizedCaseInsensitiveContains("icloud"),
                        colorHex: Self.hexString(from: cal.cgColor),
                        allowsModifications: true
                    )
                }
                .sorted { ($0.isICloud ? 0 : 1, $0.title) < ($1.isICloud ? 0 : 1, $1.title) }
        } else {
            availableReminderLists = []
        }
    }

    func selectTargetCalendar(id: String) {
        guard id != targetCalendarId else { return }
        cleanupMirroredCountdownEvents()
        targetCalendarId = id
        onExternalStoreChanged?()
    }

    func selectTargetReminderList(id: String) {
        guard id != targetReminderListId else { return }
        var ledger = ledgerStore.load()
        ledger.todoLinks.removeAll()
        ledger.deletedTodoTombstones.removeAll()
        ledgerStore.save(ledger)
        targetReminderListId = id
        onExternalStoreChanged?()
    }

    // MARK: - 统一全量/增量同步入口
    func syncAll(
        countdowns: [CountdownEvent],
        todos: [TodoItem],
        onTodoDelta: @escaping (TodoRemoteDelta, Date) -> Void
    ) async {
        guard !isApplyingSync else { return }
        isApplyingSync = true
        isSyncing = true
        lastSyncError = nil
        defer {
            isApplyingSync = false
            isSyncing = false
        }

        do {
            if syncCountdownsToCalendar && isCalendarAuthorized {
                try syncCountdownsToAppleCalendar(countdowns)
            }
            if syncTodosToReminders && isRemindersAuthorized {
                try await syncTodosWithAppleReminders(todos, onTodoDelta: onTodoDelta)
            }
            lastSyncTime = Date()
        } catch {
            lastSyncError = error.localizedDescription
        }
    }

    // MARK: - 1. 倒数日 ➔ 苹果日历（单向镜像）
    private func syncCountdownsToAppleCalendar(_ countdowns: [CountdownEvent]) throws {
        let targetCal = try ensureTargetCalendar()
        var ledger = ledgerStore.load()
        let activeIds = Set(countdowns.map { $0.id })
        let now = Date()

        // 1. 删除本地已移除的倒数日对应的日历事件
        for (eventId, record) in ledger.countdownLinks where !activeIds.contains(eventId) {
            for ekId in record.ekEventIdentifiers {
                if let existing = eventStore.event(withIdentifier: ekId) {
                    try? eventStore.remove(existing, span: .futureEvents, commit: false)
                }
            }
            ledger.countdownLinks.removeValue(forKey: eventId)
        }

        // 2. 增量创建/更新倒数日事件
        for event in countdowns {
            let newHash = CountdownCalendarMapper.contentHash(for: event, referenceDate: now)
            if let existingRecord = ledger.countdownLinks[event.id],
               existingRecord.contentHash == newHash,
               !existingRecord.ekEventIdentifiers.isEmpty,
               existingRecord.ekEventIdentifiers.allSatisfy({
                   eventStore.event(withIdentifier: $0)?.calendar.calendarIdentifier == targetCal.calendarIdentifier
               }) {
                continue
            }

            // 移除旧镜像事件再重建
            if let oldRecord = ledger.countdownLinks[event.id] {
                for ekId in oldRecord.ekEventIdentifiers {
                    if let existing = eventStore.event(withIdentifier: ekId) {
                        try? eventStore.remove(existing, span: .futureEvents, commit: false)
                    }
                }
            }

            let plannedList = CountdownCalendarMapper.planEvents(for: event, referenceDate: now)
            var newIdentifiers: [String] = []

            for planned in plannedList {
                let ekEvent = EKEvent(eventStore: eventStore)
                ekEvent.calendar = targetCal
                ekEvent.title = planned.title
                ekEvent.isAllDay = true
                ekEvent.startDate = planned.startDate
                ekEvent.endDate = planned.startDate
                ekEvent.notes = planned.notes.isEmpty ? nil : planned.notes
                ekEvent.url = URL(string: planned.urlString)

                if let rec = planned.recurrence {
                    let freq: EKRecurrenceFrequency
                    switch rec {
                    case .daily: freq = .daily
                    case .weekly: freq = .weekly
                    case .monthly: freq = .monthly
                    case .yearly: freq = .yearly
                    }
                    ekEvent.recurrenceRules = [EKRecurrenceRule(recurrenceWith: freq, interval: 1, end: nil)]
                }

                if !planned.alarmOffsetsSeconds.isEmpty {
                    ekEvent.alarms = planned.alarmOffsetsSeconds.map { EKAlarm(relativeOffset: $0) }
                }

                try eventStore.save(ekEvent, span: .futureEvents, commit: false)
                if let id = ekEvent.eventIdentifier {
                    newIdentifiers.append(id)
                }
            }

            ledger.countdownLinks[event.id] = CountdownSyncRecord(
                eventId: event.id,
                ekEventIdentifiers: newIdentifiers,
                contentHash: newHash,
                lastSyncedAt: now
            )
        }

        try eventStore.commit()
        lastLocalCommitAt = Date()
        ledgerStore.save(ledger)
    }

    // MARK: - 2. 待办 ↔ 苹果提醒事项（双向三向对账）
    private func syncTodosWithAppleReminders(
        _ localTodos: [TodoItem],
        onTodoDelta: @escaping (TodoRemoteDelta, Date) -> Void
    ) async throws {
        let snapshotCapturedAt = Date()
        let targetList = try ensureTargetReminderList()
        let ekReminders = try await fetchReminders(in: [targetList])
        let snapshots = ekReminders.map { makeSnapshot(from: $0) }

        let ledger = ledgerStore.load()
        let now = Date()
        let result = TodoReminderReconciler.reconcile(
            localTodos: localTodos,
            remoteReminders: snapshots,
            ledger: ledger,
            now: now
        )

        if result.didGuardMassDeletion {
            throw NSError(
                domain: "CountDown.EventKit",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "检测到远端有 \(result.blockedRemoteDeletionCount) 项待办异常消失（>50%），已自动拦截删除以保护本地数据"]
            )
        }

        var nextLedger = result.nextLedger
        let ekById = Dictionary(uniqueKeysWithValues: ekReminders.map { ($0.calendarItemIdentifier, $0) })

        // 删除远端
        for delId in result.reminderIdsToDeleteRemote {
            if let rem = ekById[delId] {
                try? eventStore.remove(rem, commit: false)
            }
        }

        // 更新远端
        for update in result.remindersToUpdateRemote {
            if let rem = ekById[update.reminderIdentifier] {
                applyTodo(update.todo, to: rem)
                try eventStore.save(rem, commit: false)
            }
        }

        // 新建远端
        var pendingCreatedRecords: [(todo: TodoItem, reminder: EKReminder)] = []
        for todo in result.todosToCreateRemote {
            let rem = EKReminder(eventStore: eventStore)
            rem.calendar = targetList
            applyTodo(todo, to: rem)
            try eventStore.save(rem, commit: false)
            pendingCreatedRecords.append((todo, rem))
        }

        try eventStore.commit()
        lastLocalCommitAt = Date()

        for pair in pendingCreatedRecords {
            nextLedger.todoLinks[pair.todo.id] = TodoSyncRecord(
                todoId: pair.todo.id,
                ekReminderIdentifier: pair.reminder.calendarItemIdentifier,
                ekExternalIdentifier: pair.reminder.calendarItemExternalIdentifier,
                lastSyncedHash: TodoReminderReconciler.hash(for: pair.todo),
                lastSyncedAt: now
            )
        }
        ledgerStore.save(nextLedger)

        if !result.remoteDelta.isEmpty {
            onTodoDelta(result.remoteDelta, snapshotCapturedAt)
        }
    }

    // MARK: - 读取外部日历打点（自动排除 CountDown 专用日历）
    func fetchEventsForCurrentMonth(referenceDate: Date = Date()) async {
        guard isCalendarAuthorized && showExternalCalendarDots else {
            calendarEventsByDate = [:]
            return
        }

        let cal = Calendar.current
        guard let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: referenceDate)),
              let endOfMonth = cal.date(byAdding: DateComponents(month: 1, day: 7), to: startOfMonth),
              let actualStart = cal.date(byAdding: .day, value: -7, to: startOfMonth) else {
            return
        }

        let externalCalendars = eventStore.calendars(for: .event).filter {
            $0.calendarIdentifier != targetCalendarId
        }
        guard !externalCalendars.isEmpty else {
            calendarEventsByDate = [:]
            return
        }

        let predicate = eventStore.predicateForEvents(withStart: actualStart, end: endOfMonth, calendars: externalCalendars)
        let events = eventStore.events(matching: predicate)

        var map: [String: [String]] = [:]
        let df = LunarCalendarHelper.shortDateFormatter

        for event in events {
            let key = df.string(from: event.startDate)
            map[key, default: []].append(event.title)
        }

        self.calendarEventsByDate = map
        self.lastSyncTime = Date()
    }

    func hasEvents(on date: Date) -> Bool {
        let key = LunarCalendarHelper.shortDateFormatter.string(from: date)
        return !(calendarEventsByDate[key]?.isEmpty ?? true)
    }

    func events(on date: Date) -> [String] {
        let key = LunarCalendarHelper.shortDateFormatter.string(from: date)
        return calendarEventsByDate[key] ?? []
    }

    // MARK: - 3. 日程 ↔ 系统日历（直接双向绑定）
    func fetchSchedules(around referenceDate: Date? = nil) {
        if let referenceDate {
            lastScheduleReferenceDate = referenceDate
        }
        guard isCalendarAuthorized else {
            scheduleEventsByDate = [:]
            return
        }

        let cal = Calendar.current
        guard let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: lastScheduleReferenceDate)),
              let actualStart = cal.date(byAdding: .day, value: -7, to: startOfMonth),
              let endOfMonth = cal.date(byAdding: DateComponents(month: 1, day: 7), to: startOfMonth) else {
            return
        }

        let todayStart = cal.startOfDay(for: Date())
        let upcomingEnd = cal.date(byAdding: .day, value: 15, to: todayStart) ?? endOfMonth
        let queryStart = min(actualStart, todayStart)
        let queryEnd = max(endOfMonth, upcomingEnd)

        let calendars = eventStore.calendars(for: .event).filter { ekCal in
            if hiddenScheduleCalendarIds.contains(ekCal.calendarIdentifier) {
                return false
            }
            if syncCountdownsToCalendar,
               let targetId = targetCalendarId,
               ekCal.calendarIdentifier == targetId,
               defaultScheduleCalendarId != targetId {
                return false
            }
            return true
        }

        guard !calendars.isEmpty else {
            scheduleEventsByDate = [:]
            return
        }

        let predicate = eventStore.predicateForEvents(withStart: queryStart, end: queryEnd, calendars: calendars)
        let ekEvents = eventStore.events(matching: predicate)
        let df = LunarCalendarHelper.shortDateFormatter
        var map: [String: [CalendarScheduleItem]] = [:]

        for ekEvent in ekEvents {
            guard let evStart = ekEvent.startDate else { continue }
            let evEnd = ekEvent.endDate ?? evStart
            let item = makeScheduleItem(from: ekEvent)
            let startDay = cal.startOfDay(for: evStart)
            let effectiveEnd = evEnd > evStart
                ? evEnd.addingTimeInterval(-1)
                : evEnd
            let endDay = cal.startOfDay(for: effectiveEnd)

            var cursor = max(startDay, cal.startOfDay(for: queryStart))
            let maxEndDay = min(endDay, cal.startOfDay(for: queryEnd))
            while cursor <= maxEndDay {
                let key = df.string(from: cursor)
                map[key, default: []].append(item)
                guard let nextDay = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = nextDay
            }
        }

        for (key, items) in map {
            map[key] = items.sorted {
                if $0.isAllDay != $1.isAllDay {
                    return $0.isAllDay && !$1.isAllDay
                }
                if $0.startDate != $1.startDate {
                    return $0.startDate < $1.startDate
                }
                return $0.title < $1.title
            }
        }

        self.scheduleEventsByDate = map
        self.lastSyncTime = Date()
    }

    func schedules(on date: Date) -> [CalendarScheduleItem] {
        let key = LunarCalendarHelper.shortDateFormatter.string(from: date)
        return scheduleEventsByDate[key] ?? []
    }

    func upcomingScheduleGroups(from referenceDate: Date = Date(), days: Int = 14) -> [(date: Date, items: [CalendarScheduleItem])] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        var groups: [(date: Date, items: [CalendarScheduleItem])] = []
        for offset in 0..<days {
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { continue }
            let items = schedules(on: day)
            if !items.isEmpty {
                groups.append((date: day, items: items))
            }
        }
        return groups
    }

    func scheduleDotColors(on date: Date) -> [String] {
        let items = schedules(on: date)
        var seen: Set<String> = []
        var result: [String] = []
        for item in items {
            if seen.insert(item.calendarColorHex).inserted {
                result.append(item.calendarColorHex)
                if result.count == 2 { break }
            }
        }
        return result
    }

    func preferredNewScheduleCalendarId() -> String {
        if let defId = defaultScheduleCalendarId,
           let cal = eventStore.calendar(withIdentifier: defId),
           cal.allowsContentModifications {
            return cal.calendarIdentifier
        }
        if let sysDef = eventStore.defaultCalendarForNewEvents,
           sysDef.allowsContentModifications {
            return sysDef.calendarIdentifier
        }
        return availableCalendars.first?.id ?? ""
    }

    func toggleScheduleCalendarVisibility(_ calendarId: String) {
        if hiddenScheduleCalendarIds.contains(calendarId) {
            hiddenScheduleCalendarIds.remove(calendarId)
        } else {
            hiddenScheduleCalendarIds.insert(calendarId)
        }
        fetchSchedules()
    }

    func createSchedule(draft: CalendarScheduleDraft) throws {
        guard isCalendarAuthorized else {
            throw NSError(domain: "CountDown.EventKit", code: 10, userInfo: [NSLocalizedDescriptionKey: "未获得系统日历访问权限"])
        }
        let targetCal = resolveWritableCalendar(identifier: draft.calendarIdentifier)
            ?? eventStore.defaultCalendarForNewEvents
        guard let targetCal, targetCal.allowsContentModifications else {
            throw NSError(domain: "CountDown.EventKit", code: 11, userInfo: [NSLocalizedDescriptionKey: "未找到可写入的系统日历"])
        }

        let ekEvent = EKEvent(eventStore: eventStore)
        draft.apply(to: ekEvent, calendar: targetCal)

        defaultScheduleCalendarId = targetCal.calendarIdentifier
        try eventStore.save(ekEvent, span: .thisEvent, commit: true)
        lastLocalCommitAt = Date()
        lastSyncTime = Date()
        lastSyncError = nil
        fetchSchedules()
    }

    func updateSchedule(item: CalendarScheduleItem, draft: CalendarScheduleDraft, span: EKSpan = .thisEvent) throws {
        guard isCalendarAuthorized else {
            throw NSError(domain: "CountDown.EventKit", code: 12, userInfo: [NSLocalizedDescriptionKey: "未获得系统日历访问权限"])
        }
        guard let ekEvent = findEKEvent(identifier: item.eventIdentifier, occurrenceStart: item.startDate) else {
            throw NSError(domain: "CountDown.EventKit", code: 13, userInfo: [NSLocalizedDescriptionKey: "在系统日历中未找到该日程，可能已被其他设备删除"])
        }
        let targetCal = resolveWritableCalendar(identifier: draft.calendarIdentifier) ?? ekEvent.calendar
        guard let targetCal, targetCal.allowsContentModifications else {
            throw NSError(domain: "CountDown.EventKit", code: 14, userInfo: [NSLocalizedDescriptionKey: "目标系统日历不可修改"])
        }

        draft.apply(to: ekEvent, calendar: targetCal)
        try eventStore.save(ekEvent, span: span, commit: true)
        lastLocalCommitAt = Date()
        lastSyncTime = Date()
        lastSyncError = nil
        fetchSchedules()
    }

    func deleteSchedule(item: CalendarScheduleItem, span: EKSpan = .thisEvent) throws {
        guard isCalendarAuthorized else {
            throw NSError(domain: "CountDown.EventKit", code: 15, userInfo: [NSLocalizedDescriptionKey: "未获得系统日历访问权限"])
        }
        guard let ekEvent = findEKEvent(identifier: item.eventIdentifier, occurrenceStart: item.startDate) else {
            fetchSchedules()
            return
        }
        try eventStore.remove(ekEvent, span: span, commit: true)
        lastLocalCommitAt = Date()
        lastSyncTime = Date()
        lastSyncError = nil
        fetchSchedules()
    }

    private func resolveWritableCalendar(identifier: String) -> EKCalendar? {
        if !identifier.isEmpty,
           let cal = eventStore.calendar(withIdentifier: identifier),
           cal.allowsContentModifications {
            return cal
        }
        return eventStore.defaultCalendarForNewEvents
    }

    private func findEKEvent(identifier: String, occurrenceStart: Date) -> EKEvent? {
        let start = occurrenceStart.addingTimeInterval(-60)
        let end = occurrenceStart.addingTimeInterval(60)
        let pred = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        if let matched = eventStore.events(matching: pred).first(where: { $0.eventIdentifier == identifier }) {
            return matched
        }
        return eventStore.event(withIdentifier: identifier)
    }

    private func makeScheduleItem(from ekEvent: EKEvent) -> CalendarScheduleItem {
        let recurrence: CalendarScheduleRecurrence
        if let rule = ekEvent.recurrenceRules?.first {
            switch rule.frequency {
            case .daily: recurrence = .daily
            case .weekly: recurrence = .weekly
            case .monthly: recurrence = .monthly
            case .yearly: recurrence = .yearly
            @unknown default: recurrence = .none
            }
        } else {
            recurrence = .none
        }

        let alarmOption: CalendarScheduleAlarmOption
        if let firstAlarm = ekEvent.alarms?.first {
            let offsetSeconds = Int(round(-firstAlarm.relativeOffset))
            alarmOption = CalendarScheduleAlarmOption.allCases.first(where: {
                $0 != .none && abs($0.rawValue - offsetSeconds) <= 60
            }) ?? .none
        } else {
            alarmOption = .none
        }

        let identifier = ekEvent.eventIdentifier ?? UUID().uuidString
        let evStart = ekEvent.startDate ?? Date()
        let evEnd = ekEvent.endDate ?? evStart
        let timestamp = Int(evStart.timeIntervalSince1970)
        return CalendarScheduleItem(
            id: "\(identifier)_\(timestamp)",
            eventIdentifier: identifier,
            calendarIdentifier: ekEvent.calendar.calendarIdentifier,
            calendarTitle: ekEvent.calendar.title,
            calendarColorHex: Self.hexString(from: ekEvent.calendar.cgColor),
            isEditable: ekEvent.calendar.allowsContentModifications,
            title: ekEvent.title ?? "未命名日程",
            startDate: evStart,
            endDate: evEnd,
            isAllDay: ekEvent.isAllDay,
            location: ekEvent.location ?? "",
            notes: ekEvent.notes ?? "",
            isRecurring: ekEvent.hasRecurrenceRules,
            recurrence: recurrence,
            alarmOption: alarmOption
        )
    }

    // MARK: - 内部辅助方法
    private func ensureTargetCalendar() throws -> EKCalendar {
        if let id = targetCalendarId,
           let existing = eventStore.calendar(withIdentifier: id),
           existing.allowsContentModifications {
            return existing
        }

        let defaultTitle = "CountDown 倒数日"
        if let matched = eventStore.calendars(for: .event).first(where: { $0.title == defaultTitle && $0.allowsContentModifications }) {
            targetCalendarId = matched.calendarIdentifier
            refreshContainers()
            return matched
        }

        if let source = bestWritableSource(for: .event) {
            let newCal = EKCalendar(for: .event, eventStore: eventStore)
            newCal.title = defaultTitle
            newCal.cgColor = CGColor(red: 37/255.0, green: 99/255.0, blue: 235/255.0, alpha: 1.0)
            newCal.source = source
            do {
                try eventStore.saveCalendar(newCal, commit: true)
                targetCalendarId = newCal.calendarIdentifier
                refreshContainers()
                return newCal
            } catch {
                // 若当前账户源禁止新建日历（如某些受限账户），降级到系统默认可写日历
            }
        }

        if let fallback = eventStore.defaultCalendarForNewEvents, fallback.allowsContentModifications {
            targetCalendarId = fallback.calendarIdentifier
            refreshContainers()
            return fallback
        }
        if let anyWritable = eventStore.calendars(for: .event).first(where: { $0.allowsContentModifications }) {
            targetCalendarId = anyWritable.calendarIdentifier
            refreshContainers()
            return anyWritable
        }
        throw NSError(domain: "CountDown.EventKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "未找到可写入的系统日历"])
    }

    private func ensureTargetReminderList() throws -> EKCalendar {
        if let id = targetReminderListId,
           let existing = eventStore.calendar(withIdentifier: id),
           existing.allowsContentModifications {
            return existing
        }

        let defaultTitle = "CountDown 待办"
        if let matched = eventStore.calendars(for: .reminder).first(where: { $0.title == defaultTitle && $0.allowsContentModifications }) {
            targetReminderListId = matched.calendarIdentifier
            refreshContainers()
            return matched
        }

        if let source = bestWritableSource(for: .reminder) {
            let newList = EKCalendar(for: .reminder, eventStore: eventStore)
            newList.title = defaultTitle
            newList.cgColor = CGColor(red: 249/255.0, green: 87/255.0, blue: 42/255.0, alpha: 1.0)
            newList.source = source
            do {
                try eventStore.saveCalendar(newList, commit: true)
                targetReminderListId = newList.calendarIdentifier
                refreshContainers()
                return newList
            } catch {
                // 若该源不支持新建提醒列表（如新版 CloudKit/受限源），降级到系统默认可写列表
            }
        }

        if let fallback = eventStore.defaultCalendarForNewReminders(), fallback.allowsContentModifications {
            targetReminderListId = fallback.calendarIdentifier
            refreshContainers()
            return fallback
        }
        if let anyWritable = eventStore.calendars(for: .reminder).first(where: { $0.allowsContentModifications }) {
            targetReminderListId = anyWritable.calendarIdentifier
            refreshContainers()
            return anyWritable
        }
        throw NSError(domain: "CountDown.EventKit", code: 2, userInfo: [NSLocalizedDescriptionKey: "未找到可写入的系统提醒事项列表"])
    }

    private func bestWritableSource(for entityType: EKEntityType) -> EKSource? {
        if entityType == .event, let def = eventStore.defaultCalendarForNewEvents?.source {
            return def
        }
        if entityType == .reminder, let def = eventStore.defaultCalendarForNewReminders()?.source {
            return def
        }
        let supportedSources = eventStore.sources.filter { source in
            source.calendars(for: entityType).contains(where: { $0.allowsContentModifications })
        }
        if let icloud = supportedSources.first(where: { $0.sourceType == .calDAV && $0.title.localizedCaseInsensitiveContains("icloud") }) {
            return icloud
        }
        if let first = supportedSources.first {
            return first
        }
        return eventStore.sources.first(where: { $0.sourceType == .local }) ?? eventStore.sources.first
    }

    private func cleanupMirroredCountdownEvents() {
        var ledger = ledgerStore.load()
        for (_, record) in ledger.countdownLinks {
            for ekId in record.ekEventIdentifiers {
                if let existing = eventStore.event(withIdentifier: ekId) {
                    try? eventStore.remove(existing, span: .futureEvents, commit: false)
                }
            }
        }
        try? eventStore.commit()
        ledger.countdownLinks.removeAll()
        ledgerStore.save(ledger)
    }

    private func fetchReminders(in calendars: [EKCalendar]) async throws -> [EKReminder] {
        let predicate = eventStore.predicateForReminders(in: calendars)
        let items: [EKReminder]? = await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { fetched in
                continuation.resume(returning: fetched)
            }
        }
        guard let items else {
            throw NSError(
                domain: "CountDown.EventKit",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "读取系统提醒事项失败，已中止本轮同步以保护本地待办"]
            )
        }
        return items
    }

    private func makeSnapshot(from rem: EKReminder) -> RemoteReminderSnapshot {
        let cal = Calendar(identifier: .gregorian)
        var dueDate: Date? = nil
        var hasSpecificTime = false
        var hour = 9
        var minute = 0

        if let comps = rem.dueDateComponents {
            if let h = comps.hour, let m = comps.minute {
                hasSpecificTime = true
                hour = h
                minute = m
            }
            var dayComps = DateComponents()
            dayComps.year = comps.year
            dayComps.month = comps.month
            dayComps.day = comps.day
            dueDate = cal.date(from: dayComps)
        }

        return RemoteReminderSnapshot(
            identifier: rem.calendarItemIdentifier,
            externalIdentifier: rem.calendarItemExternalIdentifier,
            title: rem.title ?? "未命名待办",
            dueDate: dueDate,
            hasSpecificTime: hasSpecificTime,
            hour: hour,
            minute: minute,
            isCompleted: rem.isCompleted,
            completionDate: rem.completionDate,
            priority: TodoReminderReconciler.todoPriority(for: rem.priority),
            notes: rem.notes ?? "",
            lastModifiedDate: rem.lastModifiedDate ?? rem.creationDate ?? Date()
        )
    }

    private func applyTodo(_ todo: TodoItem, to rem: EKReminder) {
        let cal = Calendar(identifier: .gregorian)
        rem.title = todo.title
        rem.notes = todo.notes.isEmpty ? nil : todo.notes
        rem.priority = TodoReminderReconciler.ekPriority(for: todo.priority)
        rem.isCompleted = todo.isCompleted
        rem.completionDate = todo.isCompleted ? (todo.completedAt ?? Date()) : nil
        rem.url = URL(string: "countdown://todo")

        guard let dueDate = todo.dueDate else {
            if let previousDue = rem.dueDateComponents, previousDue.hour != nil,
               let previousDate = cal.date(from: previousDue) {
                rem.alarms = rem.alarms?.filter { $0.absoluteDate != previousDate }
            }
            rem.dueDateComponents = nil
            return
        }
        var comps = cal.dateComponents([.year, .month, .day], from: dueDate)
        comps.calendar = cal
        if todo.hasSpecificTime {
            comps.hour = todo.reminderTimeHour
            comps.minute = todo.reminderTimeMinute
            comps.timeZone = .current
        }
        rem.dueDateComponents = comps

        if todo.hasSpecificTime, let alarmDate = cal.date(from: comps), !todo.isCompleted {
            rem.alarms = [EKAlarm(absoluteDate: alarmDate)]
        } else {
            rem.alarms = nil
        }
    }

    private func observeEventStoreChanges() {
        storeChangeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isApplyingSync else { return }
                if Date().timeIntervalSince(self.lastLocalCommitAt) < self.selfEchoSuppressionWindow {
                    return
                }
                self.externalDebounceTask?.cancel()
                self.externalDebounceTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled, let self, !self.isApplyingSync else { return }
                    if Date().timeIntervalSince(self.lastLocalCommitAt) < self.selfEchoSuppressionWindow {
                        return
                    }
                    await self.fetchEventsForCurrentMonth()
                    self.refreshContainers()
                    self.fetchSchedules()
                    self.onExternalStoreChanged?()
                }
            }
        }
    }

    private func loadPrefs() {
        guard let data = try? Data(contentsOf: prefsURL),
              let prefs = try? JSONDecoder().decode(SyncPreferences.self, from: data) else {
            return
        }
        self.syncCountdownsToCalendar = prefs.syncCountdownsToCalendar
        self.syncTodosToReminders = prefs.syncTodosToReminders
        self.showExternalCalendarDots = prefs.showExternalCalendarDots
        self.targetCalendarId = prefs.targetCalendarId
        self.targetReminderListId = prefs.targetReminderListId
        self.hiddenScheduleCalendarIds = Set(prefs.hiddenScheduleCalendarIds)
        self.defaultScheduleCalendarId = prefs.defaultScheduleCalendarId
    }

    private func savePrefs() {
        let prefs = SyncPreferences(
            syncCountdownsToCalendar: syncCountdownsToCalendar,
            syncTodosToReminders: syncTodosToReminders,
            showExternalCalendarDots: showExternalCalendarDots,
            targetCalendarId: targetCalendarId,
            targetReminderListId: targetReminderListId,
            hiddenScheduleCalendarIds: Array(hiddenScheduleCalendarIds),
            defaultScheduleCalendarId: defaultScheduleCalendarId
        )
        if let data = try? JSONEncoder().encode(prefs) {
            try? data.write(to: prefsURL, options: .atomic)
        }
    }
}
