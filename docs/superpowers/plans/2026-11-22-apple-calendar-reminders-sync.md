# Apple Calendar & Reminders Sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Connect CountDown with Apple Calendar (one-way mirror of countdowns/anniversaries with lunar & milestone expansion) and Apple Reminders (two-way three-way reconciliation of todos), with dedicated/selectable containers and persistent settings.

**Architecture:** Extract pure planning/mapping/reconciliation logic (`AppleSyncPlanner.swift`) and ledger persistence (`AppleSyncLedger.swift`) away from `EKEventStore` side effects so all mapping and conflict rules are unit-tested without TCC prompts. `SystemEventService.swift` acts as the EventKit gateway, `WorkbenchStore.swift` triggers debounced pushes and applies remote todo diffs silently, and `SettingsSheetView.swift` exposes dual permissions, toggles, and container pickers.

**Tech Stack:** Swift 5.10 / 6.x, macOS 14.0+, SwiftUI, EventKit (`EKEventStore`, `EKEvent`, `EKReminder`, `EKCalendar`, `EKRecurrenceRule`, `EKAlarm`), Foundation.

**Spec:** `docs/superpowers/specs/2026-11-22-apple-calendar-reminders-sync-design.md`

## Global Constraints
- Target platform: macOS 14.0+ (`Package.swift` `.macOS(.v14)`, `build.sh` `-target arm64-apple-macosx14.0`).
- Build script: `./build.sh` compiles `Sources/CountDown/Models/*.swift`, `Sources/CountDown/Services/*.swift`, `Sources/CountDown/ViewModels/*.swift`, `Sources/CountDown/Views/Components/*.swift`, `Sources/CountDown/Views/*.swift`, `Sources/CountDown/CountDownApp.swift`.
- `Info.plist` must contain `NSRemindersFullAccessUsageDescription` alongside `NSCalendarsFullAccessUsageDescription`.
- Preserve all existing `CountdownEvent` / `TodoItem` JSON persistence backward compatibility.

---

### Task 1: Permissions (`Info.plist`) & `TodoItem.updatedAt` Backward-Compatible Model Update

**Files:**
- Modify: `CountDown.app/Contents/Info.plist:31-37`
- Modify: `Sources/CountDown/Models/CountdownModels.swift:665-755`
- Modify: `Sources/CountDown/ViewModels/WorkbenchStore.swift:1341-1400`

**Interfaces:**
- Produces: `TodoItem.updatedAt: Date` (defaults to `completedAt ?? createdAt` when decoding legacy JSON; updated whenever `updateTodo`, `toggleTodo`, `rescheduleTodo`, `rescheduleAllOverdueToToday` mutates a `TodoItem`).

- [ ] **Step 1: Add `NSRemindersFullAccessUsageDescription` to `CountDown.app/Contents/Info.plist`**
Add `<key>NSRemindersFullAccessUsageDescription</key><string>用于在倒数日历中双向同步系统待办与提醒事项</string>` right after `NSRemindersUsageDescription`.

- [ ] **Step 2: Add `updatedAt: Date` to `TodoItem` in `CountdownModels.swift`**
Add `var updatedAt: Date = Date()`, include `case updatedAt` in `CodingKeys`, initialize in `init(...)` (`updatedAt: Date = Date()`), and in `init(from decoder:)` decode with fallback:
`self.updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.completedAt ?? self.createdAt`.

- [ ] **Step 3: Bump `updatedAt = Date()` on local `TodoItem` mutations in `WorkbenchStore.swift`**
In `updateTodo`, `toggleTodo`, `rescheduleTodo`, and `rescheduleAllOverdueToToday`, set `updatedAt = Date()`.

- [ ] **Step 4: Verify compilation via `./build.sh`**
Run: `./build.sh`
Expected: Exit code 0, `CountDown.app` builds cleanly.

---

### Task 2: `AppleSyncLedger` Persistence Model

**Files:**
- Create: `Sources/CountDown/Services/AppleSyncLedger.swift`

**Interfaces:**
- Produces:
  - `struct CountdownSyncRecord: Codable, Equatable` (`eventId: UUID`, `ekEventIdentifiers: [String]`, `contentHash: String`, `lastSyncedAt: Date`)
  - `struct TodoSyncRecord: Codable, Equatable` (`todoId: UUID`, `ekReminderIdentifier: String`, `ekExternalIdentifier: String?`, `lastSyncedHash: String`, `lastSyncedAt: Date`)
  - `struct AppleSyncLedgerData: Codable, Equatable` (`countdownLinks: [UUID: CountdownSyncRecord]`, `todoLinks: [UUID: TodoSyncRecord]`, `deletedTodoTombstones: [String: Date]`)
  - `final class AppleSyncLedgerStore` (`load()`, `save(_:)`, `pruneExpiredTombstones(olderThanDays:referenceDate:)`)

- [ ] **Step 1: Implement `AppleSyncLedger.swift` with atomic JSON read/write and tombstone pruning**
- [ ] **Step 2: Verify compilation via `./build.sh`**

---

### Task 3: `AppleSyncPlanner` Pure Mapping & Three-Way Reconciliation Engine + Unit Tests

**Files:**
- Create: `Sources/CountDown/Services/AppleSyncPlanner.swift`
- Create: `Tests/AppleSyncTests.swift`

**Interfaces:**
- Consumes: `CountdownEvent`, `TodoItem`, `LunarCalendarHelper`, `AppleSyncLedgerData`
- Produces:
  - `struct PlannedCalendarEvent: Equatable` (`title: String`, `startDate: Date`, `notes: String`, `urlString: String`, `recurrence: PlannedRecurrence?`, `alarmOffsetsSeconds: [TimeInterval]`)
  - `enum CountdownCalendarMapper` (`planEvents(for:referenceDate:lunarYearsAhead:milestoneYearsAhead:) -> [PlannedCalendarEvent]`, `contentHash(for:)` )
  - `struct RemoteReminderSnapshot: Equatable` (`identifier: String`, `externalIdentifier: String?`, `title: String`, `dueDate: Date?`, `hasSpecificTime: Bool`, `hour: Int`, `minute: Int`, `isCompleted: Bool`, `completionDate: Date?`, `priority: TodoPriority`, `notes: String`, `lastModifiedDate: Date`)
  - `struct TodoReconcileResult: Equatable` (`updatedLocalTodos: [TodoItem]`, `todosToCreateRemote: [TodoItem]`, `remindersToUpdateRemote: [(TodoItem, String)]`, `reminderIdsToDeleteRemote: [String]`, `nextLedger: AppleSyncLedgerData`)
  - `enum TodoReminderReconciler` (`reconcile(localTodos:remoteReminders:ledger:now:) -> TodoReconcileResult`, `hash(for:)`)

- [ ] **Step 1: Write `Tests/AppleSyncTests.swift` covering:**
  1. Single countdown event planning & alarm offset calculation
  2. Gregorian yearly/monthly/weekly/daily recurrence mapping
  3. Lunar yearly 5-year rolling Gregorian expansion
  4. Elapsed anniversary milestone expansion (3-year window)
  5. Three-way todo reconciliation: local create, remote create, remote completion backflow, remote delete removes local, local delete creates tombstone and deletes remote, simultaneous edit Last-Write-Wins.
- [ ] **Step 2: Run test binary to verify failure before implementation**
- [ ] **Step 3: Implement `Sources/CountDown/Services/AppleSyncPlanner.swift`**
- [ ] **Step 4: Run test binary via `swiftc` and verify all assertions pass**
Run: `swiftc -sdk "$(xcrun --show-sdk-path)" -target arm64-apple-macosx14.0 Sources/CountDown/Services/LunarCalendarHelper.swift Sources/CountDown/Services/ChinaHolidayService.swift Sources/CountDown/Models/CountdownModels.swift Sources/CountDown/Services/AppleSyncLedger.swift Sources/CountDown/Services/AppleSyncPlanner.swift Tests/AppleSyncTests.swift -o .build/AppleSyncTests && ./.build/AppleSyncTests`
Expected: All test cases PASS, exit code 0.

---

### Task 4: Upgrade `SystemEventService` (EventKit Gateway, Container Manager & Sync Orchestrator)

**Files:**
- Modify: `Sources/CountDown/Services/SystemEventService.swift`

**Interfaces:**
- Consumes: `AppleSyncLedgerStore`, `CountdownCalendarMapper`, `TodoReminderReconciler`
- Produces on `SystemEventService.shared`:
  - Published state: `isCalendarAuthorized`, `isRemindersAuthorized`, `syncCountdownsToCalendar`, `syncTodosToReminders`, `showExternalCalendarDots`, `targetCalendarId`, `targetReminderListId`, `availableCalendars`, `availableReminderLists`, `lastSyncError`, `isSyncing`
  - Methods: `requestCalendarAccess()`, `requestRemindersAccess()`, `syncAll(countdowns:todos:onTodosUpdated:)`, `selectTargetCalendar(id:)`, `selectTargetReminderList(id:)`, `refreshContainers()`
  - `isCalendarSyncEnabled` computed/published compatibility for `LeftCalendarPane` (`isCalendarAuthorized && showExternalCalendarDots`), while `fetchEventsForCurrentMonth` excludes `targetCalendarId`.

- [ ] **Step 1: Implement persistent sync preferences (`UserDefaults` or JSON in Application Support)**
- [ ] **Step 2: Implement dual authorization (`requestFullAccessToEvents`, `requestFullAccessToReminders`) and container discovery/creation (prefer iCloud `.calDAV`, fallback `.local`)**
- [ ] **Step 3: Implement `syncCountdownsToCalendar` (incremental diff by `contentHash` & `ekEventIdentifiers`) and `syncTodosWithReminders` (three-way reconciliation + `isApplyingSync` reentrancy guard)**
- [ ] **Step 4: Subscribe to `.EKEventStoreChanged` with 500ms debounce and exclude `targetCalendarId` in `fetchEventsForCurrentMonth`**
- [ ] **Step 5: Verify compilation via `./build.sh`**

---

### Task 5: Wire `WorkbenchStore` & `SettingsSheetView`

**Files:**
- Modify: `Sources/CountDown/ViewModels/WorkbenchStore.swift`
- Modify: `Sources/CountDown/Views/Components/SettingsSheetView.swift`

**Interfaces:**
- `WorkbenchStore` triggers debounced `SystemEventService.shared.syncAll(...)` when `countdowns` or `todos` change (guarded by `isApplyingRemoteSync` flag so remote todo backflow does not echo-push).
- When remote todo completion arrives, `WorkbenchStore` cancels local `UNUserNotificationCenter` notification for completed items.
- `SettingsSheetView` renders dual permission status/buttons, 3 sync toggles, calendar & reminder list pickers, last sync timestamp/error, and "立即同步" button.

- [ ] **Step 1: Wire `WorkbenchStore.swift` sync hooks, startup sync, and silent remote todo application**
- [ ] **Step 2: Update `SettingsSheetView.swift` `holidaysSection` EventKit console UI**
- [ ] **Step 3: Verify full app + widget build via `./build.sh` and re-run `AppleSyncTests`**
Run: `./build.sh && ./.build/AppleSyncTests`
Expected: `CountDown.app` + `CountDownWidgetExtension.appex` build & codesign with exit code 0, and all unit tests pass.
