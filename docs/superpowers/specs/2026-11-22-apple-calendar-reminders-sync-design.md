# 苹果「日历」与「提醒事项」双向连接设计规范

**文档编号**：SPEC-20261122-APPLE-SYNC  
**创建日期**：2026-11-22  
**状态**：已确认 (Approved)  
**适用平台**：macOS 14.0+（`Package.swift` 目标 `.macOS(.v14)`）  

---

## 1. 背景与目标

当前 CountDown 应用已通过 `SystemEventService.swift`（`EKEventStore`）实现**单向只读**系统日历日程并在左侧月历打紫点展示，但存在以下局限：
1. 在 CountDown 中创建的**倒数日 / 纪念日**无法同步显示在苹果自带「日历」中；
2. 在 CountDown 中创建的**待办事项**无法同步到苹果「提醒事项」（及 macOS 15+ / iOS 18+ 日历原生提醒事项视图），也无法从 iPhone/Mac 端回流完成状态与修改；
3. `Info.plist` 缺少 macOS 14+ 必需的 `NSRemindersFullAccessUsageDescription`；
4. 现有 `isCalendarSyncEnabled` 开关未持久化，且开启同步后若不排除自身日历会导致左栏月历重复打点。

**本次设计目标**：
- **倒数日 (`CountdownEvent`) ➔ 苹果日历 (`EKEvent`)**：单向镜像同步（App 为唯一事实源），支持普通单次、公历周期、农历每年重复滚动展开、正数纪念日未来里程碑展开与闹钟提醒映射。
- **待办 (`TodoItem`) ↔ 苹果提醒事项 (`EKReminder`)**：双向同步与三向对账（支持增删改、完成状态、优先级、时间与备注双向回流，防回环与删除防复活）。
- **容器隔离与可配置**：默认在最优账户源（优先 iCloud，降级本地）自动创建专用「CountDown 倒数日」与「CountDown 待办」，同时允许用户在设置中切换为任意可写系统日历/提醒列表；左栏月历只读紫点自动排除绑定的倒数日专用日历。

---

## 2. 权限与运行环境

1. **`CountDown.app/Contents/Info.plist` 权限键**：
   - 保留 `NSCalendarsUsageDescription`、`NSCalendarsFullAccessUsageDescription`、`NSRemindersUsageDescription`。
   - **新增** `NSRemindersFullAccessUsageDescription`（macOS 14+ 调用 `requestFullAccessToReminders()` 必需）。
2. **权限请求**：
   - 日历授权：`requestFullAccessToEvents()`（macOS 14+），状态检查 `EKEventStore.authorizationStatus(for: .event) == .fullAccess`。
   - 提醒事项授权：`requestFullAccessToReminders()`（macOS 14+），状态检查 `EKEventStore.authorizationStatus(for: .reminder) == .fullAccess`。
   - 权限被拒绝时，在设置页提供一键跳转系统隐私设置深链（`x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars` / `Privacy_Reminders`）。

---

## 3. 核心架构与模块划分

### 3.1 模块结构
- `Sources/CountDown/Models/CountdownModels.swift`
  - 为 `TodoItem` 增加向后兼容的 `updatedAt: Date` 字段（解码缺失时回退 `completedAt ?? createdAt`），用于双向冲突时间戳比较。
- `Sources/CountDown/Services/AppleSyncLedger.swift`
  - 持久化同步账本（存储于 `Application Support/CountDown/apple_sync_ledger.json`），记录：
    - `countdownLinks: [UUID: CountdownSyncRecord]`（`eventId` ↔ 多个 `ekEventIdentifier` + 内容哈希 `contentHash`）
    - `todoLinks: [UUID: TodoSyncRecord]`（`todoId` ↔ `ekReminderIdentifier` + `ekExternalIdentifier` + 内容哈希 + 最近同步时间）
    - `deletedTodoTombstones: [String: Date]`（记录已删除提醒事项的 `ekReminderIdentifier`，防止并发拉取时复活）
- `Sources/CountDown/Services/AppleSyncPlanner.swift`
  - 纯函数/值类型规划与对账引擎（不直接依赖真机 TCC 权限，便于完整单元测试）：
    - `CountdownCalendarMapper`：将 `CountdownEvent` 展开为 `PlannedCalendarEvent` 列表（单次、公历重复规则、未来 5 年农历公历展开、未来 3 年纪念日里程碑展开、闹钟相对偏移）。
    - `TodoReminderReconciler`：对 `localTodos`、`remoteReminders` 与 `ledger` 执行三向对账，输出 `ReconcilePlan`（待推送到系统的增删改 + 待回流到本地的增删改 + 更新后的 Ledger）。
- `Sources/CountDown/Services/SystemEventService.swift`
  - 升级为统一的 EventKit 网关与调度器：
    - 管理日历/提醒事项双权限状态、可用容器列表、专用容器创建与切换；
    - 持久化同步偏好（`syncCountdownsToCalendar`、`syncTodosToReminders`、`showExternalCalendarDots`、绑定的 `targetCalendarId` / `targetReminderListId`）；
    - 执行倒数日镜像写入与待办双向对账；
    - 监听 `NotificationCenter` `.EKEventStoreChanged`（500ms 防抖 + `isApplyingSync` 重入锁）；
    - 拉取左栏月历外部日程时自动排除 `targetCalendarId`。
- `Sources/CountDown/ViewModels/WorkbenchStore.swift`
  - 在 `countdowns` / `todos` 变更后（防抖 300ms）触发 `SystemEventService` 增量同步；
  - 接收 `SystemEventService` 回流的待办变更（使用静默更新标志避免反向回环）；
  - 接收系统端完成态回流时自动取消本地 `UNUserNotificationCenter` 通知。
- `Sources/CountDown/Views/Components/SettingsSheetView.swift`
  - 升级「日历与节假日」标签页中的 EventKit 控制台：双权限状态、三个持久化开关、日历/提醒列表选择器、最近同步时间与「立即同步」按钮。

---

## 4. 关键映射与同步规则

### 4.1 倒数日 ➔ 苹果日历 (`EKEvent`)
- **公共字段**：
  - `isAllDay = true`
  - `url = URL(string: "countdown://event/\(event.id.uuidString)")`
  - `notes`：拼接 `subtitle` 与 `customNotes`（若非空）
  - `alarms`：若 `reminderEnabled == true`，按 `advanceReminderDays` 计算相对于当天零点 `reminderTimeHour:reminderTimeMinute` 的 `EKAlarm(relativeOffset:)`（即 `TimeInterval(-days * 86400 + hour * 3600 + minute * 60)`）。
- **分支规则**：
  1. **普通单次**：1 个 `EKEvent`，日期为 `targetDate` 当天，标题为 `(isPinned ? "⭐ " : "⏳ ") + title`。
  2. **公历重复** (`.daily`/`.weekly`/`.monthly`/`.yearly`)：1 个 `EKEvent`，起始为 `targetDate`，附加对应 `EKRecurrenceRule`。
  3. **农历每年重复** (`.lunarYearly`)：通过 `LunarCalendarHelper.nextLunarOccurrence` 从参考日所在年起滚动展开未来 **5 年** 的公历日期，生成最多 5 个独立全天 `EKEvent`（标题附农历说明）。
  4. **正数纪念日** (`isElapsedAnniversary`)：生成起始日事件 + 未来 **3 年内** 关键里程碑（复用 `allAnniversaryMilestones(from:)`），标题格式 `🎉 \(event.title) · \(milestone.title)`，若开启 `reminderEnabled` 则按 `milestoneReminderEnabled` 与 `milestoneAdvanceReminderDays` 挂载闹钟。

### 4.2 待办 ↔ 苹果提醒事项 (`EKReminder`)
- **字段映射**：
  - `title` ↔ `EKReminder.title`
  - `scheduledDate` + `hasSpecificTime` + `reminderTimeHour/Minute` ↔ `dueDateComponents`（无具体时间只填 `year/month/day`；有具体时间填 `year/month/day/hour/minute` 并设置 `EKAlarm(absoluteDate:)`）
  - `priority` (`.high`/`.medium`/`.normal`) ↔ `EKReminder.priority` (`1` / `5` / `9`)
  - `isCompleted` / `completedAt` ↔ `EKReminder.isCompleted` / `completionDate`
  - `notes` ↔ `EKReminder.notes`
  - `url` 写入 `countdown://todo`
- **三向对账规则**：
  - 本地新增（无 Ledger 记录）➔ 创建 `EKReminder` 并写入 Ledger。
  - 系统新增（绑定列表内有、Ledger 无记录、且不在墓碑中）➔ 导入为新 `TodoItem` 并写入 Ledger。
  - 仅单侧哈希变化 ➔ 变化侧覆盖另一侧。
  - 双侧哈希均变化 ➔ 比较 `local.updatedAt` 与 `remote.lastModifiedDate`（Last-Write-Wins），完成态不同步时优先保留更新的修改时间。
  - 系统侧消失且 Ledger 曾记录 ➔ 删除本地 `TodoItem` 并移除 Ledger。
  - 本地删除（原本在 Ledger 中）➔ 删除系统 `EKReminder` 并记录短周期墓碑（7 天过期清理）。
