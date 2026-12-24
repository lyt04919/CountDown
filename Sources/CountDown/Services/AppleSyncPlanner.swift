import Foundation
import CryptoKit

// MARK: - 倒数日 ➔ 苹果日历规划模型与映射器

enum PlannedRecurrence: String, Equatable, Codable {
    case daily
    case weekly
    case monthly
    case yearly
}

struct PlannedCalendarEvent: Equatable {
    let title: String
    let startDate: Date
    let notes: String
    let urlString: String
    let recurrence: PlannedRecurrence?
    let alarmOffsetsSeconds: [TimeInterval]
}

enum CountdownCalendarMapper {
    static func planEvents(
        for event: CountdownEvent,
        referenceDate: Date = Date(),
        lunarYearsAhead: Int = 5,
        milestoneYearsAhead: Int = 3
    ) -> [PlannedCalendarEvent] {
        let cal = Calendar(identifier: .gregorian)
        let urlString = "countdown://event/\(event.id.uuidString)"
        let baseNotes = buildNotes(subtitle: event.subtitle, customNotes: event.customNotes)

        // 1. 正数纪念日：保留起始日 + 未来 N 年内关键里程碑
        if event.usesMilestoneReminders(from: referenceDate) {
            var results: [PlannedCalendarEvent] = []
            let originDay = cal.startOfDay(for: event.targetDate)
            results.append(PlannedCalendarEvent(
                title: "💖 \(event.title) · 纪念起始日",
                startDate: originDay,
                notes: baseNotes,
                urlString: urlString,
                recurrence: nil,
                alarmOffsetsSeconds: []
            ))

            let maxDate = cal.date(byAdding: .year, value: max(1, milestoneYearsAhead), to: cal.startOfDay(for: referenceDate)) ?? referenceDate
            let milestones = event.allAnniversaryMilestones(from: referenceDate)
                .filter { !$0.isCompleted && $0.targetDate <= maxDate }

            let milestoneAlarms = event.reminderEnabled
                ? buildMilestoneAlarmOffsets(
                    milestoneReminderEnabled: event.milestoneReminderEnabled,
                    advanceDays: event.milestoneAdvanceReminderDays,
                    hour: event.reminderTimeHour,
                    minute: event.reminderTimeMinute
                )
                : []

            for m in milestones {
                let mDay = cal.startOfDay(for: m.targetDate)
                results.append(PlannedCalendarEvent(
                    title: "🎉 \(event.title) · \(m.title)",
                    startDate: mDay,
                    notes: baseNotes.isEmpty ? "纪念日里程碑：\(m.title)" : "\(baseNotes)\n纪念日里程碑：\(m.title)",
                    urlString: urlString,
                    recurrence: nil,
                    alarmOffsetsSeconds: milestoneAlarms
                ))
            }
            return results
        }

        let standardAlarms = event.reminderEnabled
            ? buildAlarmOffsets(
                advanceDays: event.advanceReminderDays,
                hour: event.reminderTimeHour,
                minute: event.reminderTimeMinute
            )
            : []
        let prefix = event.isPinned ? "⭐ " : "⏳ "

        // 2. 农历每年重复：滚动展开未来 N 年的公历日期
        if event.repeatRule == .lunarYearly {
            var results: [PlannedCalendarEvent] = []
            var cursor = cal.startOfDay(for: referenceDate)
            let lunarLabel = LunarCalendarHelper.fullLunarMonthDay(for: event.targetDate)
            let years = max(1, lunarYearsAhead)

            for _ in 0..<years {
                let occurrence = cal.startOfDay(for: event.nextOccurrenceDate(from: cursor))
                let lunarNotes = baseNotes.isEmpty ? "农历 \(lunarLabel)（每年农历重复）" : "\(baseNotes)\n农历 \(lunarLabel)（每年农历重复）"
                results.append(PlannedCalendarEvent(
                    title: "\(prefix)\(event.title)",
                    startDate: occurrence,
                    notes: lunarNotes,
                    urlString: urlString,
                    recurrence: nil,
                    alarmOffsetsSeconds: standardAlarms
                ))
                cursor = cal.date(byAdding: .day, value: 1, to: occurrence) ?? occurrence.addingTimeInterval(86_400)
            }
            return results
        }

        // 3. 单次或公历周期重复
        let recurrence: PlannedRecurrence?
        switch event.repeatRule {
        case .none, .lunarYearly:
            recurrence = nil
        case .daily:
            recurrence = .daily
        case .weekly:
            recurrence = .weekly
        case .monthly:
            recurrence = .monthly
        case .yearly:
            recurrence = .yearly
        }

        let startDay = cal.startOfDay(for: event.targetDate)
        return [
            PlannedCalendarEvent(
                title: "\(prefix)\(event.title)",
                startDate: startDay,
                notes: baseNotes,
                urlString: urlString,
                recurrence: recurrence,
                alarmOffsetsSeconds: standardAlarms
            )
        ]
    }

    private static let isoDateFormatter: ISO8601DateFormatter = {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        return df
    }()

    static func contentHash(for event: CountdownEvent, referenceDate: Date = Date()) -> String {
        let planned = planEvents(for: event, referenceDate: referenceDate)
        let payload = planned.map { item in
            let alarms = item.alarmOffsetsSeconds.map { String(Int($0)) }.joined(separator: ",")
            return "\(item.title)|\(isoDateFormatter.string(from: item.startDate))|\(item.notes)|\(item.recurrence?.rawValue ?? "none")|\(alarms)"
        }.joined(separator: "||")
        return sha256Hex(payload)
    }

    private static func buildNotes(subtitle: String, customNotes: String) -> String {
        let parts = [subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
                     customNotes.trimmingCharacters(in: .whitespacesAndNewlines)]
            .filter { !$0.isEmpty }
        return parts.joined(separator: "\n")
    }

    private static func buildAlarmOffsets(advanceDays: [Int], hour: Int, minute: Int) -> [TimeInterval] {
        let timeOfDaySeconds = TimeInterval(hour * 3600 + minute * 60)
        return Array(Set(advanceDays)).sorted().map { dayBefore in
            TimeInterval(-dayBefore * 86_400) + timeOfDaySeconds
        }
    }

    private static func buildMilestoneAlarmOffsets(
        milestoneReminderEnabled: Bool,
        advanceDays: [Int],
        hour: Int,
        minute: Int
    ) -> [TimeInterval] {
        var days = advanceDays.filter { $0 > 0 }
        if milestoneReminderEnabled {
            days.append(0)
        }
        return buildAlarmOffsets(advanceDays: days, hour: hour, minute: minute)
    }
}

// MARK: - 待办 ↔ 苹果提醒事项 双向三向对账引擎

struct RemoteReminderSnapshot: Equatable {
    let identifier: String
    let externalIdentifier: String?
    let title: String
    let dueDate: Date?
    let hasSpecificTime: Bool
    let hour: Int
    let minute: Int
    let isCompleted: Bool
    let completionDate: Date?
    let priority: TodoPriority
    let notes: String
    let lastModifiedDate: Date
}

struct RemoteTodoUpdate: Equatable {
    let todo: TodoItem
    let reminderIdentifier: String
}

struct TodoRemoteDelta: Equatable {
    let inserted: [TodoItem]
    let updated: [TodoItem]
    let deletedIds: [UUID]

    static let empty = TodoRemoteDelta(inserted: [], updated: [], deletedIds: [])

    var isEmpty: Bool {
        inserted.isEmpty && updated.isEmpty && deletedIds.isEmpty
    }
}

enum TodoLocalDeltaMerger {
    /// 将远端增量变更安全合并到当前最新的本地列表，保留同步期间用户的并发本地修改
    static func merge(
        liveTodos: [TodoItem],
        delta: TodoRemoteDelta,
        snapshotCapturedAt: Date
    ) -> [TodoItem] {
        let deletedSet = Set(delta.deletedIds)
        let updatedById = Dictionary(uniqueKeysWithValues: delta.updated.map { ($0.id, $0) })

        var merged: [TodoItem] = []
        merged.reserveCapacity(liveTodos.count + delta.inserted.count)

        for live in liveTodos {
            let editedDuringSync = live.updatedAt > snapshotCapturedAt
            if deletedSet.contains(live.id) {
                if editedDuringSync {
                    merged.append(live)
                }
                continue
            }
            if let remoteUpdate = updatedById[live.id], !editedDuringSync {
                merged.append(remoteUpdate)
            } else {
                merged.append(live)
            }
        }

        let existingIds = Set(merged.map { $0.id })
        let newInserts = delta.inserted.filter { !existingIds.contains($0.id) }
        if !newInserts.isEmpty {
            merged.insert(contentsOf: newInserts, at: 0)
        }
        return merged
    }
}

struct TodoReconcileResult: Equatable {
    let updatedLocalTodos: [TodoItem]
    let didChangeLocalTodos: Bool
    let remoteDelta: TodoRemoteDelta
    let todosToCreateRemote: [TodoItem]
    let remindersToUpdateRemote: [RemoteTodoUpdate]
    let reminderIdsToDeleteRemote: [String]
    let nextLedger: AppleSyncLedgerData
    let didGuardMassDeletion: Bool
    let blockedRemoteDeletionCount: Int
}

enum TodoReminderReconciler {
    static func ekPriority(for priority: TodoPriority) -> Int {
        switch priority {
        case .high: return 1
        case .medium: return 5
        case .normal: return 9
        }
    }

    static func todoPriority(for ekPriority: Int) -> TodoPriority {
        switch ekPriority {
        case 1...4: return .high
        case 5: return .medium
        default: return .normal
        }
    }

    static func hash(for todo: TodoItem) -> String {
        let dateKey = todo.dueDate.map(dateKey(for:)) ?? "none"
        let timeKey = todo.dueDate != nil && todo.hasSpecificTime
            ? String(format: "%02d:%02d", todo.reminderTimeHour, todo.reminderTimeMinute) : "allday"
        let raw = "\(todo.title)|\(dateKey)|\(timeKey)|\(todo.isCompleted)|\(todo.priority.rawValue)|\(todo.notes)"
        return sha256Hex(raw)
    }

    static func hash(for remote: RemoteReminderSnapshot) -> String {
        let dateKey = remote.dueDate.map(dateKey(for:)) ?? "none"
        let timeKey = remote.dueDate != nil && remote.hasSpecificTime
            ? String(format: "%02d:%02d", remote.hour, remote.minute) : "allday"
        let raw = "\(remote.title)|\(dateKey)|\(timeKey)|\(remote.isCompleted)|\(remote.priority.rawValue)|\(remote.notes)"
        return sha256Hex(raw)
    }

    private static func dateKey(for date: Date) -> String {
        let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 1970, comps.month ?? 1, comps.day ?? 1)
    }

    static func reconcile(
        localTodos: [TodoItem],
        remoteReminders: [RemoteReminderSnapshot],
        ledger: AppleSyncLedgerData,
        now: Date = Date()
    ) -> TodoReconcileResult {
        var nextLedger = ledger
        nextLedger.pruneExpiredTombstones(referenceDate: now)

        let localById = Dictionary(uniqueKeysWithValues: localTodos.map { ($0.id, $0) })
        let remoteById = Dictionary(uniqueKeysWithValues: remoteReminders.map { ($0.identifier, $0) })

        var resultLocalTodos: [TodoItem] = []
        var didChangeLocal = false
        var remoteInserted: [TodoItem] = []
        var remoteUpdated: [TodoItem] = []
        var remoteDeletedIds: [UUID] = []
        var toCreateRemote: [TodoItem] = []
        var toUpdateRemote: [RemoteTodoUpdate] = []
        var toDeleteRemote: [String] = []

        var matchedRemoteIds = Set<String>()

        // 预检远端批量消失保护：若已关联待办超过 50%（且总数 >= 2）同时从远端消失，中止本轮删除防误删
        let linkedLocalDeletions = localTodos.filter { local in
            guard let link = ledger.todoLinks[local.id] else { return false }
            return remoteById[link.ekReminderIdentifier] == nil
        }
        let linkedCount = ledger.todoLinks.count
        if linkedCount >= 2 && linkedLocalDeletions.count * 2 > linkedCount {
            return TodoReconcileResult(
                updatedLocalTodos: localTodos,
                didChangeLocalTodos: false,
                remoteDelta: .empty,
                todosToCreateRemote: [],
                remindersToUpdateRemote: [],
                reminderIdsToDeleteRemote: [],
                nextLedger: ledger,
                didGuardMassDeletion: true,
                blockedRemoteDeletionCount: linkedLocalDeletions.count
            )
        }

        // 1. 遍历本地已有待办，与 Ledger 及远端比对
        for var local in localTodos {
            if let link = nextLedger.todoLinks[local.id] {
                if let remote = remoteById[link.ekReminderIdentifier] {
                    matchedRemoteIds.insert(remote.identifier)
                    // 旧版导入无截止日期的提醒时，会记录远端哈希并把导入日期填入本地。
                    if local.hasDueDate == nil, remote.dueDate == nil, !local.hasSpecificTime {
                        var undated = local
                        undated.hasDueDate = false
                        if hash(for: undated) == link.lastSyncedHash {
                            local = undated
                            if hash(for: remote) == link.lastSyncedHash {
                                remoteUpdated.append(undated)
                                didChangeLocal = true
                            }
                        }
                    }
                    let localHash = hash(for: local)
                    let remoteHash = hash(for: remote)
                    let localChanged = localHash != link.lastSyncedHash
                    let remoteChanged = remoteHash != link.lastSyncedHash

                    if !localChanged && !remoteChanged {
                        resultLocalTodos.append(local)
                    } else if localChanged && !remoteChanged {
                        // 仅本地改：推送到远端
                        resultLocalTodos.append(local)
                        toUpdateRemote.append(RemoteTodoUpdate(todo: local, reminderIdentifier: remote.identifier))
                        nextLedger.todoLinks[local.id] = TodoSyncRecord(
                            todoId: local.id,
                            ekReminderIdentifier: remote.identifier,
                            ekExternalIdentifier: remote.externalIdentifier,
                            lastSyncedHash: localHash,
                            lastSyncedAt: now
                        )
                    } else if !localChanged && remoteChanged {
                        // 仅远端改：回写到本地
                        let merged = applyRemote(remote, onto: local, fallbackDate: now)
                        resultLocalTodos.append(merged)
                        remoteUpdated.append(merged)
                        didChangeLocal = true
                        nextLedger.todoLinks[local.id] = TodoSyncRecord(
                            todoId: local.id,
                            ekReminderIdentifier: remote.identifier,
                            ekExternalIdentifier: remote.externalIdentifier,
                            lastSyncedHash: hash(for: merged),
                            lastSyncedAt: now
                        )
                    } else {
                        // 双端同时改：比较更新时间戳（Last-Write-Wins）
                        if local.updatedAt >= remote.lastModifiedDate {
                            resultLocalTodos.append(local)
                            toUpdateRemote.append(RemoteTodoUpdate(todo: local, reminderIdentifier: remote.identifier))
                            nextLedger.todoLinks[local.id] = TodoSyncRecord(
                                todoId: local.id,
                                ekReminderIdentifier: remote.identifier,
                                ekExternalIdentifier: remote.externalIdentifier,
                                lastSyncedHash: localHash,
                                lastSyncedAt: now
                            )
                        } else {
                            let merged = applyRemote(remote, onto: local, fallbackDate: now)
                            resultLocalTodos.append(merged)
                            remoteUpdated.append(merged)
                            didChangeLocal = true
                            nextLedger.todoLinks[local.id] = TodoSyncRecord(
                                todoId: local.id,
                                ekReminderIdentifier: remote.identifier,
                                ekExternalIdentifier: remote.externalIdentifier,
                                lastSyncedHash: hash(for: merged),
                                lastSyncedAt: now
                            )
                        }
                    }
                } else {
                    // Ledger 有记录但远端已消失 ➔ 说明在苹果提醒事项中被删除
                    nextLedger.todoLinks.removeValue(forKey: local.id)
                    remoteDeletedIds.append(local.id)
                    didChangeLocal = true
                }
            } else {
                // 本地新建（尚未关联远端）
                resultLocalTodos.append(local)
                toCreateRemote.append(local)
            }
        }

        // 2. 处理本地已删除但 Ledger 仍保留的记录 ➔ 删除远端并记墓碑
        for (todoId, link) in ledger.todoLinks where localById[todoId] == nil {
            if remoteById[link.ekReminderIdentifier] != nil {
                toDeleteRemote.append(link.ekReminderIdentifier)
                matchedRemoteIds.insert(link.ekReminderIdentifier)
            }
            nextLedger.deletedTodoTombstones[link.ekReminderIdentifier] = now
            nextLedger.todoLinks.removeValue(forKey: todoId)
        }

        // 3. 处理远端新增的未关联提醒事项 ➔ 导入到本地（排除墓碑）
        for remote in remoteReminders where !matchedRemoteIds.contains(remote.identifier) {
            if nextLedger.deletedTodoTombstones[remote.identifier] != nil {
                continue
            }
            let imported = makeLocalTodo(from: remote, fallbackDate: now)
            resultLocalTodos.insert(imported, at: 0)
            remoteInserted.append(imported)
            didChangeLocal = true
            nextLedger.todoLinks[imported.id] = TodoSyncRecord(
                todoId: imported.id,
                ekReminderIdentifier: remote.identifier,
                ekExternalIdentifier: remote.externalIdentifier,
                lastSyncedHash: hash(for: remote),
                lastSyncedAt: now
            )
        }

        return TodoReconcileResult(
            updatedLocalTodos: resultLocalTodos,
            didChangeLocalTodos: didChangeLocal,
            remoteDelta: TodoRemoteDelta(
                inserted: remoteInserted,
                updated: remoteUpdated,
                deletedIds: remoteDeletedIds
            ),
            todosToCreateRemote: toCreateRemote,
            remindersToUpdateRemote: toUpdateRemote,
            reminderIdsToDeleteRemote: toDeleteRemote,
            nextLedger: nextLedger,
            didGuardMassDeletion: false,
            blockedRemoteDeletionCount: 0
        )
    }

    private static func applyRemote(_ remote: RemoteReminderSnapshot, onto local: TodoItem, fallbackDate: Date) -> TodoItem {
        let scheduled = remote.dueDate ?? local.scheduledDate
        let hour = remote.hasSpecificTime ? remote.hour : local.reminderTimeHour
        let minute = remote.hasSpecificTime ? remote.minute : local.reminderTimeMinute
        return TodoItem(
            id: local.id,
            title: remote.title,
            scheduledDate: scheduled,
            hasDueDate: remote.dueDate != nil,
            timeTag: TodoItem.buildStaticTimeTag(
                date: scheduled,
                priority: remote.priority,
                hasSpecificTime: remote.hasSpecificTime,
                hour: hour,
                minute: minute
            ),
            isCompleted: remote.isCompleted,
            priority: remote.priority,
            priorityColorHex: remote.priority.colorHex,
            notes: remote.notes,
            hasSpecificTime: remote.hasSpecificTime,
            reminderTimeHour: hour,
            reminderTimeMinute: minute,
            reminderEnabled: remote.dueDate != nil && (remote.hasSpecificTime || local.reminderEnabled),
            completedPomodoros: local.completedPomodoros,
            createdAt: local.createdAt,
            completedAt: remote.isCompleted ? (remote.completionDate ?? local.completedAt ?? fallbackDate) : nil,
            updatedAt: remote.lastModifiedDate
        )
    }

    private static func makeLocalTodo(from remote: RemoteReminderSnapshot, fallbackDate: Date) -> TodoItem {
        let cal = Calendar(identifier: .gregorian)
        let scheduled = remote.dueDate ?? cal.startOfDay(for: fallbackDate)
        return TodoItem(
            title: remote.title,
            scheduledDate: scheduled,
            hasDueDate: remote.dueDate != nil,
            isCompleted: remote.isCompleted,
            priority: remote.priority,
            notes: remote.notes,
            hasSpecificTime: remote.hasSpecificTime,
            reminderTimeHour: remote.hour,
            reminderTimeMinute: remote.minute,
            reminderEnabled: remote.hasSpecificTime,
            createdAt: remote.lastModifiedDate,
            completedAt: remote.isCompleted ? (remote.completionDate ?? remote.lastModifiedDate) : nil,
            updatedAt: remote.lastModifiedDate
        )
    }
}

private func sha256Hex(_ input: String) -> String {
    let digest = SHA256.hash(data: Data(input.utf8))
    return digest.map { String(format: "%02x", $0) }.joined()
}
