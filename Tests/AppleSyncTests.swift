import EventKit
import Foundation

func assertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String, file: String = #file, line: Int = #line) {
    if lhs != rhs {
        fputs("❌ FAIL (\(file):\(line)): \(message)\n   expected: \(rhs)\n   actual:   \(lhs)\n", stderr)
        exit(1)
    }
}

func assertTrue(_ condition: Bool, _ message: String, file: String = #file, line: Int = #line) {
    if !condition {
        fputs("❌ FAIL (\(file):\(line)): \(message)\n", stderr)
        exit(1)
    }
}

@main
struct AppleSyncTestsMain {
    static func main() {
        testSingleCountdownPlanningAndAlarms()
        testGregorianRecurrencePlanning()
        testAnchoredRecurrence()
        testLunarDateRoundTrips()
        testNextRecurringReminder()
        testLunarYearlyExpansion()
        testElapsedAnniversaryMilestoneExpansion()
        testReconcileLocalAndRemoteCreate()
        testUndatedReminderReconciliation()
        testScheduleEditPreservesEventKitFields()
        testReconcileRemoteCompletionAndDelete()
        testReconcileLocalDeleteTombstoneAndConflict()
        testReconcileMassDeletionGuard()
        testDeltaMergePreservesConcurrentLocalEdits()
        print("✅ All AppleSyncTests passed!")
    }

    static func makeDate(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d))!
    }

    static func testAnchoredRecurrence() {
        var event = CountdownEvent(
            title: "纪念日", subtitle: "", targetDate: makeDate(2026, 1, 31),
            startDate: makeDate(2026, 1, 1), category: .anniversary,
            repeatRule: .monthly, icon: "gift", colorHex: "#2563EB", includesToday: true
        )
        assertEqual(event.nextOccurrenceDate(from: makeDate(2026, 2, 1)), makeDate(2026, 2, 28), "Clamp in a short month")
        assertEqual(event.nextOccurrenceDate(from: makeDate(2026, 3, 1)), makeDate(2026, 3, 31), "Keep the original day in the next month")
        event.repeatRule = .yearly
        event.targetDate = makeDate(2024, 2, 29)
        let leapDay = makeDate(2028, 2, 29)
        assertEqual(event.nextOccurrenceDate(from: makeDate(2028, 1, 1)), leapDay, "Recover the original leap day")
        assertTrue(!event.isElapsedAnniversary(from: leapDay), "Repeating anniversary stays in countdown mode")
        assertEqual(CountdownCalendarMapper.planEvents(for: event, referenceDate: leapDay).first?.recurrence, .yearly, "Keep Apple Calendar recurrence on the anniversary")
        assertEqual(WidgetCalendarMath.nextOccurrence(targetDate: event.targetDate, referenceDate: leapDay, rule: .yearly), leapDay, "Widget shares the recurrence rule")
    }

    static func testLunarDateRoundTrips() {
        for date in [makeDate(2026, 1, 15), makeDate(2026, 2, 16), makeDate(2026, 2, 17), makeDate(2025, 7, 25)] {
            let lunar = LunarCalendarHelper.lunarComponents(from: date)
            assertEqual(
                LunarCalendarHelper.gregorianDateFromLunar(lunarYear: lunar.year, lunarMonth: lunar.month, lunarDay: lunar.day, isLeap: lunar.isLeap),
                date,
                "Lunar round-trip needs to preserve the year and leap month"
            )
        }
        assertEqual(LunarCalendarHelper.lunarComponents(from: makeDate(2026, 1, 15)).year, 2025, "Before Lunar New Year still belongs to the previous lunar year")
        assertEqual(LunarCalendarHelper.gregorianDateFromLunar(lunarYear: 2026, lunarMonth: 2, lunarDay: 30), nil, "Reject day 30 in a short month")
        assertTrue(LunarCalendarHelper.lunarComponents(from: makeDate(2025, 7, 25)).isLeap, "Exercise a real leap month")
        let next = WidgetCalendarMath.nextLunarOccurrence(targetDate: makeDate(2025, 7, 25), referenceDate: makeDate(2026, 1, 15))
        let nextLunar = LunarCalendarHelper.lunarComponents(from: next)
        assertEqual(nextLunar.month, 6, "Use the same lunar month if there is no equivalent leap month")
        assertTrue(!nextLunar.isLeap && next > makeDate(2026, 1, 15), "Keep the next lunar occurrence in the future")
    }

    static func testNextRecurringReminder() {
        let day = makeDate(2026, 3, 1)
        let afterReminder = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: day)!
        var event = CountdownEvent(
            title: "每周提醒", subtitle: "", targetDate: day, startDate: day,
            category: .anniversary, repeatRule: .weekly, icon: "gift", colorHex: "#2563EB",
            reminderEnabled: true, reminderTimeHour: 9
        )
        let expected = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: makeDate(2026, 3, 5))
        assertEqual(event.nextStandardReminder(daysBefore: 3, after: afterReminder), expected, "A passed advance reminder rolls forward to the next cycle")
        let expectedOnDay = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: makeDate(2026, 3, 8))
        assertEqual(event.nextStandardReminder(daysBefore: 0, after: afterReminder), expectedOnDay, "Passed same-day reminder rolls forward")
        event.repeatRule = .none
        assertEqual(event.nextStandardReminder(daysBefore: 0, after: afterReminder), nil, "A one-off event does not roll forward")
        assertTrue(!event.usesMilestoneReminders(from: day), "Keep ordinary reminders on the target day")
    }

    static func testUndatedReminderReconciliation() {
        let now = makeDate(2026, 12, 15)
        func snapshot(dueDate: Date?, modified: Date = now) -> RemoteReminderSnapshot {
            RemoteReminderSnapshot(
                identifier: "undated", externalIdentifier: nil, title: "Without a deadline",
                dueDate: dueDate, hasSpecificTime: false, hour: 9, minute: 0,
                isCompleted: false, completionDate: nil, priority: .normal, notes: "", lastModifiedDate: modified
            )
        }
        let remote = snapshot(dueDate: nil)
        let imported = TodoReminderReconciler.reconcile(localTodos: [], remoteReminders: [remote], ledger: AppleSyncLedgerData(), now: now)
        let todo = imported.updatedLocalTodos[0]
        assertEqual(todo.dueDate, nil, "An imported undated reminder must stay undated")
        assertTrue(!todo.isOverdue(relativeTo: makeDate(2026, 12, 16)), "Undated reminder is never overdue")
        let saved = try! JSONDecoder().decode(TodoItem.self, from: JSONEncoder().encode(todo))
        assertEqual(saved.dueDate, nil, "Persist the absence of a deadline")

        func reconcile(_ local: TodoItem, _ remote: RemoteReminderSnapshot, ledger: AppleSyncLedgerData? = nil) -> TodoReconcileResult {
            TodoReminderReconciler.reconcile(localTodos: [local], remoteReminders: [remote], ledger: ledger ?? imported.nextLedger, now: now)
        }
        assertTrue(reconcile(saved, remote).remindersToUpdateRemote.isEmpty, "A second sync must not add a deadline")
        var edited = saved
        edited.title = "Updated title"
        let edits = reconcile(edited, remote).remindersToUpdateRemote
        assertEqual(edits.count, 1, "Sync the title change")
        assertEqual(edits.first?.todo.hasDueDate, false, "A title edit must preserve the missing date")

        edited.title = saved.title
        edited.hasDueDate = true
        let added = reconcile(edited, remote)
        assertEqual(added.remindersToUpdateRemote.first?.todo.dueDate, now, "Allow explicitly scheduling an undated reminder")
        let cleared = reconcile(edited, remote, ledger: added.nextLedger)
        assertEqual(cleared.remoteDelta.updated.first?.hasDueDate, false, "A deadline removed on Apple Reminders stays removed")
        let dated = reconcile(saved, snapshot(dueDate: now))
        assertEqual(dated.remoteDelta.updated.first?.dueDate, now, "Import an explicitly added deadline")

        var legacyJSON = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(edited)) as! [String: Any]
        legacyJSON.removeValue(forKey: "hasDueDate")
        let legacy = try! JSONDecoder().decode(TodoItem.self, from: JSONSerialization.data(withJSONObject: legacyJSON))
        assertEqual(legacy.dueDate, now, "Legacy dated tasks keep their stored date")
        let migrated = reconcile(legacy, remote)
        assertTrue(migrated.remindersToUpdateRemote.isEmpty, "Avoid exporting a legacy import's placeholder date")
        assertEqual(migrated.remoteDelta.updated.first?.hasDueDate, false, "Persist the corrected legacy import")
    }

    static func testScheduleEditPreservesEventKitFields() {
        let store = EKEventStore()
        let calendar = EKCalendar(for: .event, eventStore: store)
        let event = EKEvent(eventStore: store)
        let start = makeDate(2026, 12, 15)
        let end = start.addingTimeInterval(120)
        event.calendar = calendar
        event.title = "Original"
        event.startDate = start
        event.endDate = end
        event.notes = "  Keep spacing  "
        let rule = EKRecurrenceRule(
            recurrenceWith: .weekly, interval: 2,
            daysOfTheWeek: [EKRecurrenceDayOfWeek(.monday), EKRecurrenceDayOfWeek(.wednesday)],
            daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil,
            daysOfTheYear: nil, setPositions: nil,
            end: EKRecurrenceEnd(occurrenceCount: 8)
        )
        event.recurrenceRules = [rule]
        let absoluteAlarm = start.addingTimeInterval(-3600)
        event.alarms = [EKAlarm(relativeOffset: -900), EKAlarm(absoluteDate: absoluteAlarm)]
        let original = CalendarScheduleItem(
            id: "test", eventIdentifier: "test", calendarIdentifier: calendar.calendarIdentifier,
            calendarTitle: "Test", calendarColorHex: "#2563EB", isEditable: true,
            title: "Original", startDate: start, endDate: end, isAllDay: false,
            location: "", notes: "  Keep spacing  ", isRecurring: true,
            recurrence: .weekly, alarmOption: .fifteenMinutes
        )
        var draft = CalendarScheduleDraft.fromItem(original)
        draft.title = "Updated"
        draft.apply(to: event, calendar: calendar)
        assertEqual(event.title, "Updated", "Apply the title change")
        assertEqual(event.endDate, end, "Preserve the original duration on a title-only edit")
        assertEqual(event.notes, "  Keep spacing  ", "Preserve unedited notes")
        assertEqual(event.recurrenceRules?.first?.interval, 2, "Preserve the recurrence interval")
        assertEqual(event.recurrenceRules?.first?.daysOfTheWeek?.count, 2, "Preserve the weekdays")
        assertEqual(event.recurrenceRules?.first?.recurrenceEnd?.occurrenceCount, 8, "Preserve the recurrence limit")
        assertEqual(event.alarms?.count, 2, "Preserve both alarms")
        assertTrue(event.alarms?.contains { $0.absoluteDate == absoluteAlarm } == true, "Preserve the absolute alarm")
        draft.replacesRecurrence = true
        draft.replacesAlarms = true
        draft.apply(to: event, calendar: calendar)
        assertEqual(event.recurrenceRules?.first?.interval, 1, "Explicitly choosing weekly replaces the custom rule")
        assertEqual(event.alarms?.count, 1, "Explicitly choosing a single alarm replaces the previous alarms")
        draft.recurrence = .none
        draft.alarmOption = .none
        draft.apply(to: event, calendar: calendar)
        assertTrue(event.recurrenceRules?.isEmpty != false, "Allow removing the recurrence")
        assertTrue(event.alarms?.isEmpty != false, "Allow removing the alarms")
    }

    static func testSingleCountdownPlanningAndAlarms() {
        let ref = makeDate(2026, 11, 22)
        let target = makeDate(2026, 12, 25)
        let evt = CountdownEvent(
            title: "圣诞节",
            subtitle: "2026年12月25日",
            targetDate: target,
            startDate: ref,
            category: .holiday,
            repeatRule: .none,
            icon: "gift.fill",
            colorHex: "#F9572A",
            isPinned: true,
            reminderEnabled: true,
            advanceReminderDays: [0, 3],
            reminderTimeHour: 9,
            reminderTimeMinute: 30,
            customNotes: "准备礼物"
        )

        let planned = CountdownCalendarMapper.planEvents(for: evt, referenceDate: ref)
        assertEqual(planned.count, 1, "Single countdown should produce 1 event")
        assertEqual(planned[0].title, "⭐ 圣诞节", "Pinned countdown should have star prefix")
        assertEqual(planned[0].recurrence, nil, "Single countdown should have no recurrence")
        assertEqual(planned[0].urlString, "countdown://event/\(evt.id.uuidString)", "Should include deep link")
        assertTrue(planned[0].notes.contains("准备礼物"), "Notes should contain customNotes")

        // 0 days before @ 09:30 = +34200s; 3 days before @ 09:30 = -3*86400 + 34200 = -225000s
        assertEqual(planned[0].alarmOffsetsSeconds.sorted(), [-225000, 34200], "Alarm offsets should match")
    }

    static func testGregorianRecurrencePlanning() {
        let ref = makeDate(2026, 11, 22)
        let evt = CountdownEvent(
            title: "发薪日",
            subtitle: "每月重复",
            targetDate: makeDate(2026, 12, 10),
            startDate: ref,
            category: .work,
            repeatRule: .monthly,
            icon: "briefcase",
            colorHex: "#2563EB"
        )
        let planned = CountdownCalendarMapper.planEvents(for: evt, referenceDate: ref)
        assertEqual(planned.count, 1, "Gregorian monthly countdown produces 1 recurring event")
        assertEqual(planned[0].recurrence, .monthly, "Should map to monthly recurrence")
        assertEqual(planned[0].title, "⏳ 发薪日", "Unpinned countdown should have hourglass prefix")
    }

    static func testLunarYearlyExpansion() {
        let ref = makeDate(2026, 11, 22)
        let momBirthday = makeDate(2026, 11, 14) // 2026农历十月初六已过，应从2027开始展开5年
        let evt = CountdownEvent(
            title: "妈妈生日",
            subtitle: "农历十月初六",
            targetDate: momBirthday,
            startDate: ref,
            category: .anniversary,
            repeatRule: .lunarYearly,
            icon: "gift.fill",
            colorHex: "#8B5CF6",
            isLunar: true
        )
        let planned = CountdownCalendarMapper.planEvents(for: evt, referenceDate: ref, lunarYearsAhead: 5)
        assertEqual(planned.count, 5, "Lunar yearly should expand 5 upcoming Gregorian occurrences")
        for i in 1..<planned.count {
            assertTrue(planned[i].startDate > planned[i - 1].startDate, "Expanded lunar dates must strictly increase")
            assertEqual(planned[i].recurrence, nil, "Expanded lunar events are standalone non-recurring events")
        }
    }

    static func testElapsedAnniversaryMilestoneExpansion() {
        let ref = makeDate(2026, 11, 22)
        let start = makeDate(2026, 10, 1) // ~52 days ago -> 100天, 1周年, 520天, 2周年, 1000天, 3周年...
        let evt = CountdownEvent(
            title: "在一起纪念日",
            subtitle: "始于 2026-10-01",
            targetDate: start,
            startDate: start,
            category: .anniversary,
            repeatRule: .none,
            icon: "heart.fill",
            colorHex: "#10B981",
            includesToday: true,
            reminderEnabled: true,
            milestoneReminderEnabled: true,
            milestoneAdvanceReminderDays: [3]
        )
        let planned = CountdownCalendarMapper.planEvents(for: evt, referenceDate: ref, milestoneYearsAhead: 3)
        assertTrue(planned.count >= 3, "Elapsed anniversary should include start date + upcoming milestones within 3 years")
        assertTrue(planned.contains(where: { $0.title.contains("100 天") }), "Should contain 100 天 milestone")
        assertTrue(planned.contains(where: { $0.title.contains("1 周年") }), "Should contain 1 周年 milestone")
    }

    static func testReconcileLocalAndRemoteCreate() {
        let now = makeDate(2026, 11, 22)
        let localTodo = TodoItem(
            title: "本地新建待办",
            scheduledDate: now,
            priority: .high,
            hasSpecificTime: true,
            reminderTimeHour: 14,
            reminderTimeMinute: 0,
            createdAt: now,
            updatedAt: now
        )
        let remoteNew = RemoteReminderSnapshot(
            identifier: "rem-remote-1",
            externalIdentifier: "ext-1",
            title: "iPhone 新建待办",
            dueDate: now,
            hasSpecificTime: false,
            hour: 9,
            minute: 0,
            isCompleted: false,
            completionDate: nil,
            priority: .medium,
            notes: "从手机添加",
            lastModifiedDate: now
        )

        let result = TodoReminderReconciler.reconcile(
            localTodos: [localTodo],
            remoteReminders: [remoteNew],
            ledger: AppleSyncLedgerData(),
            now: now
        )

        assertEqual(result.todosToCreateRemote.count, 1, "Should push local new todo to remote")
        assertEqual(result.todosToCreateRemote[0].id, localTodo.id, "Created remote todo ID should match")
        assertEqual(result.updatedLocalTodos.count, 2, "Should import remote new todo into local")
        assertTrue(result.didChangeLocalTodos, "Should mark local todos changed")
        assertTrue(result.updatedLocalTodos.contains(where: { $0.title == "iPhone 新建待办" && $0.priority == .medium }), "Imported todo should preserve fields")
        assertTrue(result.nextLedger.todoLinks.values.contains(where: { $0.ekReminderIdentifier == "rem-remote-1" }), "Ledger should link imported reminder")
    }

    static func testReconcileRemoteCompletionAndDelete() {
        let t0 = makeDate(2026, 11, 20)
        let t1 = makeDate(2026, 11, 22)

        let todoA = TodoItem(title: "待办A", scheduledDate: t0, isCompleted: false, createdAt: t0, updatedAt: t0)
        let todoB = TodoItem(title: "待办B", scheduledDate: t0, isCompleted: false, createdAt: t0, updatedAt: t0)

        var ledger = AppleSyncLedgerData()
        ledger.todoLinks[todoA.id] = TodoSyncRecord(
            todoId: todoA.id,
            ekReminderIdentifier: "rem-A",
            ekExternalIdentifier: nil,
            lastSyncedHash: TodoReminderReconciler.hash(for: todoA),
            lastSyncedAt: t0
        )
        ledger.todoLinks[todoB.id] = TodoSyncRecord(
            todoId: todoB.id,
            ekReminderIdentifier: "rem-B",
            ekExternalIdentifier: nil,
            lastSyncedHash: TodoReminderReconciler.hash(for: todoB),
            lastSyncedAt: t0
        )

        // rem-A completed remotely; rem-B deleted remotely
        let remA = RemoteReminderSnapshot(
            identifier: "rem-A",
            externalIdentifier: nil,
            title: "待办A",
            dueDate: t0,
            hasSpecificTime: false,
            hour: 9,
            minute: 0,
            isCompleted: true,
            completionDate: t1,
            priority: .normal,
            notes: "",
            lastModifiedDate: t1
        )

        let result = TodoReminderReconciler.reconcile(
            localTodos: [todoA, todoB],
            remoteReminders: [remA],
            ledger: ledger,
            now: t1
        )

        assertEqual(result.updatedLocalTodos.count, 1, "Remote-deleted todoB should be removed locally")
        assertEqual(result.updatedLocalTodos[0].id, todoA.id, "todoA should remain")
        assertTrue(result.updatedLocalTodos[0].isCompleted, "todoA should become completed from remote")
        assertTrue(result.nextLedger.todoLinks[todoB.id] == nil, "todoB link should be cleared")
    }

    static func testReconcileLocalDeleteTombstoneAndConflict() {
        let t0 = makeDate(2026, 11, 20)
        let t1 = t0.addingTimeInterval(3600)
        let t2 = t0.addingTimeInterval(7200)

        let todoDeletedLocally = TodoItem(title: "已删", scheduledDate: t0, createdAt: t0, updatedAt: t0)
        let todoConflict = TodoItem(title: "本地最新标题", scheduledDate: t0, createdAt: t0, updatedAt: t2)

        var ledger = AppleSyncLedgerData()
        ledger.todoLinks[todoDeletedLocally.id] = TodoSyncRecord(
            todoId: todoDeletedLocally.id,
            ekReminderIdentifier: "rem-del",
            ekExternalIdentifier: nil,
            lastSyncedHash: TodoReminderReconciler.hash(for: todoDeletedLocally),
            lastSyncedAt: t0
        )
        ledger.todoLinks[todoConflict.id] = TodoSyncRecord(
            todoId: todoConflict.id,
            ekReminderIdentifier: "rem-conf",
            ekExternalIdentifier: nil,
            lastSyncedHash: "old-hash-before-both-edited",
            lastSyncedAt: t0
        )

        let remDel = RemoteReminderSnapshot(
            identifier: "rem-del",
            externalIdentifier: nil,
            title: "已删",
            dueDate: t0,
            hasSpecificTime: false,
            hour: 9,
            minute: 0,
            isCompleted: false,
            completionDate: nil,
            priority: .normal,
            notes: "",
            lastModifiedDate: t0
        )
        let remConf = RemoteReminderSnapshot(
            identifier: "rem-conf",
            externalIdentifier: nil,
            title: "远端较旧标题",
            dueDate: t0,
            hasSpecificTime: false,
            hour: 9,
            minute: 0,
            isCompleted: false,
            completionDate: nil,
            priority: .normal,
            notes: "",
            lastModifiedDate: t1
        )

        let result = TodoReminderReconciler.reconcile(
            localTodos: [todoConflict],
            remoteReminders: [remDel, remConf],
            ledger: ledger,
            now: t2
        )

        assertEqual(result.reminderIdsToDeleteRemote, ["rem-del"], "Locally deleted todo should trigger remote delete")
        assertTrue(result.nextLedger.deletedTodoTombstones["rem-del"] != nil, "Tombstone should be recorded")
        assertEqual(result.remindersToUpdateRemote.count, 1, "Newer local edit should win conflict and push to remote")
        assertEqual(result.remindersToUpdateRemote[0].todo.title, "本地最新标题", "Local newer title should win")
    }

    static func testReconcileMassDeletionGuard() {
        let t0 = makeDate(2026, 11, 20)
        let t1 = makeDate(2026, 11, 22)

        let todo1 = TodoItem(title: "待办1", scheduledDate: t0, createdAt: t0, updatedAt: t0)
        let todo2 = TodoItem(title: "待办2", scheduledDate: t0, createdAt: t0, updatedAt: t0)
        let todo3 = TodoItem(title: "待办3", scheduledDate: t0, createdAt: t0, updatedAt: t0)

        var ledger = AppleSyncLedgerData()
        for (idx, todo) in [todo1, todo2, todo3].enumerated() {
            ledger.todoLinks[todo.id] = TodoSyncRecord(
                todoId: todo.id,
                ekReminderIdentifier: "rem-\(idx + 1)",
                ekExternalIdentifier: nil,
                lastSyncedHash: TodoReminderReconciler.hash(for: todo),
                lastSyncedAt: t0
            )
        }

        // 远端突然全部消失（如 iCloud 同步异常或权限切换）
        let result = TodoReminderReconciler.reconcile(
            localTodos: [todo1, todo2, todo3],
            remoteReminders: [],
            ledger: ledger,
            now: t1
        )

        assertTrue(result.didGuardMassDeletion, "Should trigger mass-deletion guard when >50% of linked todos disappear remotely")
        assertEqual(result.blockedRemoteDeletionCount, 3, "Should report 3 blocked deletions")
        assertEqual(result.updatedLocalTodos.count, 3, "All 3 local todos must be preserved")
        assertTrue(!result.didChangeLocalTodos, "Should not mark local todos changed when guarded")
        assertEqual(result.nextLedger.todoLinks.count, 3, "Ledger links must be preserved")
    }

    static func testDeltaMergePreservesConcurrentLocalEdits() {
        let t0 = makeDate(2026, 11, 20)
        let snapshotTime = t0.addingTimeInterval(100)
        let afterSnapshot = t0.addingTimeInterval(200)

        let todoEditedConcurrently = TodoItem(title: "用户刚改的标题", scheduledDate: t0, createdAt: t0, updatedAt: afterSnapshot)
        let todoToUpdateFromRemote = TodoItem(title: "旧标题", scheduledDate: t0, createdAt: t0, updatedAt: t0)
        let todoToDeleteFromRemote = TodoItem(title: "远端已删", scheduledDate: t0, createdAt: t0, updatedAt: t0)
        let todoCreatedConcurrently = TodoItem(title: "同步期间新建", scheduledDate: t0, createdAt: afterSnapshot, updatedAt: afterSnapshot)

        let liveTodos = [todoCreatedConcurrently, todoEditedConcurrently, todoToUpdateFromRemote, todoToDeleteFromRemote]

        var remoteUpdated = todoToUpdateFromRemote
        remoteUpdated.title = "手机端新标题"
        remoteUpdated.updatedAt = snapshotTime

        var staleRemoteOverwrite = todoEditedConcurrently
        staleRemoteOverwrite.title = "远端旧标题"
        staleRemoteOverwrite.updatedAt = snapshotTime

        let remoteInserted = TodoItem(title: "手机端新建", scheduledDate: t0, createdAt: snapshotTime, updatedAt: snapshotTime)

        let delta = TodoRemoteDelta(
            inserted: [remoteInserted],
            updated: [remoteUpdated, staleRemoteOverwrite],
            deletedIds: [todoToDeleteFromRemote.id]
        )

        let merged = TodoLocalDeltaMerger.merge(
            liveTodos: liveTodos,
            delta: delta,
            snapshotCapturedAt: snapshotTime
        )

        assertTrue(merged.contains(where: { $0.id == todoCreatedConcurrently.id }), "Concurrent local insert must survive")
        assertEqual(merged.first(where: { $0.id == todoEditedConcurrently.id })?.title, "用户刚改的标题", "Concurrent local edit must not be overwritten")
        assertEqual(merged.first(where: { $0.id == todoToUpdateFromRemote.id })?.title, "手机端新标题", "Non-conflicting remote update should apply")
        assertTrue(!merged.contains(where: { $0.id == todoToDeleteFromRemote.id }), "Non-conflicting remote delete should apply")
        assertTrue(merged.contains(where: { $0.id == remoteInserted.id }), "Remote insert should apply")
    }
}
