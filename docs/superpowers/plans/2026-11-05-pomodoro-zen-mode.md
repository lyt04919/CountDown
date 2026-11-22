# 沉浸式双模全屏番茄钟 (Zen Mode) 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 为 CountDown 应用实现原生 macOS 沉浸全屏番茄钟 (Zen Mode)，支持经典翻页时钟 (Flip Clock) 与呼吸暗黑极简 (Minimalist Dark) 双模皮肤切换、防休眠漂移绝对时间戳引擎、标准四轮番茄/休息循环，以及全屏下的待办协同。

**Architecture:** 
1. 在 `WorkbenchStore` 中重构计时核心，引入 `PomodoroPhase` 状态机与 `targetEndTime` 绝对时间戳，支持四轮循环与偏好持久化；
2. 独立封装 `FlipClockComponents.swift` 实现 3D 拟物翻页卡片，`ZenModeOverlayView.swift` 承载全屏沉浸容器、自动隐退控制器与双模皮肤；
3. 在 `MainWorkbenchView` 顶层以平滑弹簧动画挂载沉浸层，并在 `RightSidebarPane` 计时面板提供沉浸入口与轮次进度。

**Tech Stack:** macOS 14+, Swift 5.10, SwiftUI, AppKit, UserNotifications, Combine.

**Spec:** `docs/superpowers/specs/2026-11-05-pomodoro-zen-mode-design.md`

## Global Constraints

- 平台与环境：macOS 14.0+, Swift 5.10, SPM 架构构建无报错无警告；
- 零额外大体积音视频依赖：不引入外部重度白噪音音频，保持纯净轻量；
- 防休眠时钟飘移：严禁依赖单纯的 `Timer` 减秒计次，必须以 `targetEndTime` 结合现实时间做绝对校准；
- 零死角退出全屏：键盘 `ESC` 键必须保证在任何输入焦点下均能秒退回工作台；
- 状态强同步：工作台侧边栏、底部迷你条、全屏沉浸模式与系统菜单栏统一由 `WorkbenchStore` 响应式驱动。

---

### Task 1: 计时引擎底层加固与番茄循环状态机

**Files:**
- Modify: `Sources/CountDown/ViewModels/WorkbenchStore.swift:40-230, 480-550, 750-830`

**Interfaces:**
- Produces:
  ```swift
  enum PomodoroPhase: String, CaseIterable, Codable { case focus = "专注"; case shortBreak = "短休"; case longBreak = "长休" }
  enum ZenClockSkin: String, CaseIterable, Codable { case flipClock = "翻页时钟"; case minimalistDark = "呼吸极简" }
  @Published var currentPomodoroPhase: PomodoroPhase
  @Published var currentCycleIndex: Int // 1...4
  @Published var targetEndTime: Date?
  @Published var isZenModeActive: Bool
  @Published var zenClockSkin: ZenClockSkin
  @Published var todayPomodoroCount: Int
  func skipToNextPhase()
  func startBreakPhase()
  func toggleZenMode()
  ```

- [x] **Step 1: 在 `WorkbenchStore.swift` 中定义新枚举与核心属性**

在 `SidebarMainTab` 下方增加 `PomodoroPhase` 与 `ZenClockSkin` 定义，并在 `WorkbenchStore` 中添加对应的 `@Published` 字段：

```swift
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
        case .focus: return "#F9572A"
        case .shortBreak: return "#10B981"
        case .longBreak: return "#3B82F6"
        }
    }
}

// MARK: - 沉浸全屏时钟皮肤
enum ZenClockSkin: String, CaseIterable, Codable {
    case flipClock = "翻页时钟"
    case minimalistDark = "呼吸极简"
}
```

在 `WorkbenchStore` 的属性区增加：
```swift
    // 专注番茄钟升级状态
    @Published var currentPomodoroPhase: PomodoroPhase = .focus
    @Published var currentCycleIndex: Int = 1 // 1..4
    @Published var targetEndTime: Date? = nil
    @Published var isZenModeActive: Bool = false
    @Published var zenClockSkin: ZenClockSkin = .flipClock
    @Published var todayPomodoroCount: Int = 0
    private var lastFocusRecordDate: String = ""
```

- [x] **Step 2: 重构计时引擎与防休眠漂移逻辑**

修改 `startLiveClock()` 中的计时驱动代码，使用绝对时间戳：
```swift
    // 专注倒计时驱动（基于 targetEndTime 防休眠漂移）
    if self.isFocusRunning {
        if let target = self.targetEndTime {
            let remaining = max(0, Int(target.timeIntervalSince(tick)))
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
```

- [x] **Step 3: 实现阶段流转、完成提示与控制器方法**

在 `WorkbenchStore` 中实现核心动作方法：
```swift
    func toggleFocusTimer() {
        if isFocusRunning {
            // 暂停：清除 targetEndTime，保留当前 remainingSeconds
            isFocusRunning = false
            targetEndTime = nil
        } else {
            // 启动：计算绝对截止时间
            isFocusRunning = true
            targetEndTime = Date().addingTimeInterval(TimeInterval(focusRemainingSeconds))
        }
    }

    func resetFocusTimer(minutes: Int? = nil) {
        let m = minutes ?? currentPomodoroPhase.defaultMinutes
        selectedFocusMinutes = m
        focusRemainingSeconds = m * 60
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = false
    }

    func handlePhaseCompletion() {
        isFocusRunning = false
        targetEndTime = nil
        focusCompletedCelebration = true
        triggerFocusCompletionAlert()

        if currentPomodoroPhase == .focus {
            todayPomodoroCount += 1
            focusTotalMinutesToday += selectedFocusMinutes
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
        resetFocusTimer(minutes: currentPomodoroPhase.defaultMinutes)
        toggleFocusTimer()
    }

    func skipToNextPhase() {
        if currentPomodoroPhase == .focus {
            startBreakPhase()
        } else {
            currentPomodoroPhase = .focus
            resetFocusTimer(minutes: 25)
        }
    }

    func toggleZenMode() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            isZenModeActive.toggle()
        }
    }
```

- [x] **Step 4: 在 `savePreferences()` 和 `loadPreferences()` 中增加持久化与跨天重置**

存储并还原 `todayPomodoroCount`、`focusTotalMinutesToday`、`lastFocusRecordDate` 与 `zenClockSkin`。

- [x] **Step 5: 验证编译通过**

运行：`swift build`  
预期：Build complete，无编译错误。

---

### Task 2: 独立拟真翻页时钟组件开发 (`FlipClockComponents.swift`)

**Files:**
- Create: `Sources/CountDown/Views/Components/FlipClockComponents.swift`

**Interfaces:**
- Consumes: `focusRemainingSeconds: Int`, `isFocusRunning: Bool`
- Produces: `FlipClockTimerView`, `FlipDigitPairView`, `FlipCardHalfView`

- [x] **Step 1: 实现翻页时钟单片与 3D 翻转卡片视图**

创建 `Sources/CountDown/Views/Components/FlipClockComponents.swift`，包含：
1. `FlipCardHalfView`：卡片上半部（`isTop: true`）与卡片下半部（`isTop: false`），中间有 1.5pt 深黑分割线与内阴影；
2. `FlipDigitCardView`：单张 0~9 数字卡片，监听数字变化时通过 `.rotation3DEffect` 进行上半部下坠翻转，翻折角度 0 ➔ 90 ➔ 180 度，并结合透明度与阴影增强空间真实感；
3. `FlipDigitPairView`：双位数展示（如 `05`、`25`），由两个独立的 `FlipDigitCardView` 组合；
4. `FlipClockTimerView`：布局 `[MM 分钟对] : [SS 秒数对]`，中间为带有微弱呼吸或跳动的圆点冒号。

- [x] **Step 2: 验证独立翻页组件编译**

运行：`swift build`  
预期：Build complete。

---

### Task 3: 全屏沉浸容器与呼吸暗黑极简皮肤 (`ZenModeOverlayView.swift`)

**Files:**
- Create: `Sources/CountDown/Views/Components/ZenModeOverlayView.swift`

**Interfaces:**
- Consumes: `WorkbenchStore`
- Produces: `ZenModeOverlayView`, `MinimalistDarkTimerView`

- [x] **Step 1: 实现呼吸暗黑极简皮肤 (`MinimalistDarkTimerView`)**

在组件中实现现代呼吸纯黑皮肤：
- 居中展示 110pt 等宽粗体数字（Monospaced Rounded）；
- 外围环绕 260pt 纤细进度环，线宽 4pt；根据当前阶段 (`currentPomodoroPhase`) 呈现橙红、翡翠绿或宁静蓝；
- 呼吸微光：通过持续平滑动画驱动进度环辉光微动。

- [x] **Step 2: 实现全屏沉浸容器 (`ZenModeOverlayView`)**

容器功能：
1. **背景与按键监听**：纯黑 `#0A0A0C` 背景；挂载全局键盘监听 `.onKeyPress(.escape)`，按 ESC 触发 `store.isZenModeActive = false`；
2. **鼠标闲置 2.5 秒自动隐藏控制器**：
   - 监听鼠标移动或 hover，更新 `lastMouseMoveTime`；
   - 启动定时检查，2.5 秒无操作后将顶部栏与底部控制栏透明度平滑过渡为 `0`；鼠标一动立即恢复为 `1`；
3. **顶部悬浮栏**：
   - 左侧：若有 `linkedFocusTodo`，展示「🔥 专注目标：标题」以及「标为完成 ✓」按钮；
   - 右侧：半透明圆形「退出全屏」关闭按钮；
4. **中部核心区**：根据 `store.zenClockSkin` 动态切换 `FlipClockTimerView` 与 `MinimalistDarkTimerView`；
5. **底部悬浮控制台**：
   - 阶段指示（如：`第 1/4 轮 · 专注中`）；
   - 操作按钮：`[开始/暂停]`、`[重置]`、`[跳过此阶段 ➔]`；
   - 皮肤切换胶囊：`[ ◫ 翻页时钟 | ◉ 呼吸极简 ]`。

- [x] **Step 3: 验证编译通过**

运行：`swift build`  
预期：Build complete。

---

### Task 4: 主窗口挂载、侧边栏入口与全局协同

**Files:**
- Modify: `Sources/CountDown/CountDownApp.swift:1-130`
- Modify: `Sources/CountDown/Views/RightSidebarPane.swift:650-845`

**Interfaces:**
- Consumes: `ZenModeOverlayView`, `WorkbenchStore.isZenModeActive`

- [x] **Step 1: 在 `MainWorkbenchView` 中全屏覆盖挂载 `ZenModeOverlayView`**

在 `CountDownApp.swift` 的 `MainWorkbenchView` 根 `ZStack` 中挂载：
```swift
if store.isZenModeActive {
    ZenModeOverlayView(store: store)
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
        .zIndex(999)
}
```
添加平滑弹簧动画配置。

- [x] **Step 2: 在 `RightSidebarPane.swift` 计时面板中集成入口与状态展示**

在 `focusTimerView`（计时面板）中：
1. 顶部新增「全屏沉浸 Zen」入口按钮（带 `arrow.up.left.and.arrow.down.right` 扩展图标），点击触发 `store.toggleZenMode()`；
2. 在表盘上方显示四轮番茄循环状态指示器（如：4 个小圆点或 🍅 标记，高亮当前第几轮）；
3. 增加当前阶段标签（`专注 25m` / `短休 5m` / `长休 15m`）；
4. 当阶段完成时，提供醒目的「进入短休」或「进入下一轮」引导按钮。

- [x] **Step 3: 优化顶部系统菜单栏 (`MenuBarExtra`)**

在 `CountDownApp.swift` 中，当处于专注或休息时，菜单栏动态显示对应阶段图标与倒计时（如专注显示 `flame.fill`，休息显示 `cup.and.saucer.fill`）。

- [x] **Step 4: 运行应用并验证构建**

运行：`swift build`  
预期：Build complete 成功，无任何编译警告或错误。

---

### Task 5: 综合联调与端到端功能验收

**Files:**
- Verify all modified files

- [x] **Step 1: 启动应用并测试主工作台**

运行 `./build.sh` 或启动应用，确认侧边栏三合一 Tab 切换正常。

- [x] **Step 2: 验证全屏沉浸 (Zen Mode) 体验**
1. 点击「全屏沉浸」按钮，主窗口无缝平滑铺满纯黑沉浸层；
2. 验证按下键盘 `ESC` 键立即平滑退出；
3. 验证鼠标静止 2.5 秒后控制栏与关闭按钮完全隐退，鼠标移动时瞬时淡入；
4. 验证点击底部胶囊在「翻页时钟 (Flip Clock)」与「呼吸暗黑极简 (Minimalist Dark)」之间自由切换，翻页动效立体流畅；
5. 验证全屏内关联待办任务时，点击「标为完成 ✓」能实时同步勾选待办。

- [x] **Step 3: 验证番茄状态机与持久化**
1. 验证 25m 专注 ➔ 5m 短休 ➔ 4 轮循环推进逻辑；
2. 验证跳过当前阶段功能；
3. 验证退出重启后今日番茄累计数与时长成功保留。
