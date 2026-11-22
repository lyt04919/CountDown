# 沉浸式双模全屏番茄钟 (Zen Mode) 设计规范

**文档编号**：SPEC-20261105-POMODORO-ZEN  
**创建日期**：2026-11-05  
**状态**：已评审 (Approved)  
**作者**：Antigravity & 开发者团队  

---

## 1. 背景与目标

现有 CountDown 应用中已集成基础的倒数秒表逻辑，但存在以下体验与技术局限：
1. **沉浸感不足**：计时仅能在右侧侧边栏微型面板中展示，缺乏全屏排开干扰的仪式感与视觉冲击力；
2. **时钟易漂移**：基于系统每秒计次减 1，Mac 盒盖睡眠或系统卡顿时会导致倒计时严重滞后；
3. **流程未闭环**：仅有单一专注时长，缺乏标准番茄工作法（专注 ➔ 短休 ➔ 长休）的科学循环流转；
4. **数据易丢失**：今日专注时长未做持久化，应用重启即归零。

**本次优化目标**：
在剔除白噪音等外部重度依赖的前提下，实现**纯净轻量的原生 macOS 沉浸全屏专注 (Zen Mode)**，支持**双模视觉皮肤（经典翻页时钟 vs 现代呼吸暗黑）**，并加固底层防休眠漂移的时间戳引擎与四轮番茄循环状态机。

---

## 2. 状态机与核心数据模型 (`WorkbenchStore.swift`)

### 2.1 番茄阶段枚举 (`PomodoroPhase`)
```swift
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
        case .focus: return "#F9572A"      // 活力暖橙
        case .shortBreak: return "#10B981" // 清新翡翠绿
        case .longBreak: return "#3B82F6"  // 宁静天空蓝
        }
    }
}
```

### 2.2 沉浸皮肤类型 (`ZenClockSkin`)
```swift
enum ZenClockSkin: String, CaseIterable, Codable {
    case flipClock = "翻页时钟"
    case minimalistDark = "呼吸极简"
}
```

### 2.3 核心状态与绝对时间戳校准
* `currentPomodoroPhase: PomodoroPhase`：当前所处阶段（默认 `.focus`）。
* `currentCycleIndex: Int`：当前四轮循环中的第几个番茄（1 ~ 4）。
* `targetEndTime: Date?`：启动计时时标记的绝对目标截止时间戳。
  - **防漂移公式**：
    $$\text{remainingSeconds} = \max(0, \text{Int}(\text{targetEndTime}.\text{timeIntervalSinceNow}))$$
  - Mac 睡眠开盖后，实时计算真实剩余秒数，超时立即触发阶段完成。
* `isZenModeActive: Bool`：全屏沉浸覆盖层开关。
* `zenClockSkin: ZenClockSkin`：当前选中的皮肤偏好（持久化保存）。
* `todayPomodoroCount: Int`：今日累计完成的番茄钟数量（持久化保存）。
* `focusTotalMinutesToday: Int`：今日累计专注总分钟数（持久化保存，跨天自动重置）。

---

## 3. 视图层级与组件设计

```
MainWorkbenchView
└── ZStack / Overlay
    ├── LeftCalendarPane (工作台左栏月历)
    ├── RightSidebarPane (工作台右栏)
    │   └── focusTimerView (常规计时面板，含「全屏沉浸」入口胶囊与阶段切换提示)
    └── ZenModeOverlayView (条件渲染：isZenModeActive == true)
        ├── 背景层：OLED 纯黑 (#0A0A0C) 及全局快捷键监听 (ESC 退出)
        ├── 顶部浮栏 (Auto-Hide)：
        │   ├── 关联待办胶囊：「🔥 正在专注：{title} · 标为完成 ✓」
        │   └── 退出按钮 (右上角半透明关闭胶囊)
        ├── 核心时钟区 (居中)：
        │   ├── Case .flipClock ➔ FlipClockTimerView
        │   │   ├── FlipDigitPair (MM 分钟翻牌)
        │   │   ├── 闪烁冒号分隔符 (Colon)
        │   │   └── FlipDigitPair (SS 秒钟翻牌)
        │   └── Case .minimalistDark ➔ MinimalistDarkTimerView
        │       ├── 柔光呼吸进度环 (Breath Ring)
        │       └── 100pt+ 超大等宽圆润倒计时 (Monospaced Rounded)
        └── 底部浮控台 (Auto-Hide)：
            ├── 阶段信息指示：第 1/4 轮番茄 · 专注阶段
            ├── 核心操作组：[播放/暂停] [重置] [跳过此阶段 ➔]
            └── 皮肤切换胶囊：[ 翻页时钟 ◫ | 呼吸极简 ◉ ]
```

---

## 4. 关键交互与视觉规范

### 4.1 鼠标闲置自动隐退 (Auto-Hide Controls)
* 当用户进入 Zen Mode 全屏后，启动 2.5 秒的闲置计时器；
* 若无鼠标指针移动事件，顶部任务栏、关闭按钮、底部控制台透明度平滑动画（`.opacity(0)`）淡出隐匿；
* 鼠标移动时（通过 `.onContinuousHover` 或原生跟踪），立即以 `.easeInOut(duration: 0.2)` 淡入复现。

### 4.2 经典翻页时钟 (Flip Clock) 规范
* **卡片几何**：
  * 单张数字卡片宽 84pt、高 118pt，圆角 12pt；
  * 卡片水平中央带 1.5pt 的半透明深黑分割缝隙与上下边缘微内阴影；
  * 材质底色采用哑光炭墨黑 `#181A20`，数字采用 `#F8FAFC` 大号粗体字体。
* **翻转动效**：
  * 秒数递减时，上半卡片通过 `.rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0))` 模拟重力下坠翻折，带来真实的机械钟仪式感。

### 4.3 呼吸暗黑极简 (Minimalist Dark) 规范
* **纯黑背景**：底色 `#000000` / `#08090C`；
* **呼吸光晕**：围绕倒计时的一道细轮廓进度环（直径 260pt，线宽 4pt），配合当前阶段的主题色渐变（如专注期橙红色、休息期翡翠绿），透明度在 0.5 到 0.85 之间伴随时间平缓呼吸；
* **排版**：108pt 特粗等宽数字，居中沉稳呈现。

### 4.4 待办深度协同
* 全屏沉浸模式下，若关联了未完成待办，顶部显示目标；
* 用户可直接在全屏下点击「标为完成 ✓」，触发状态流转打勾动画，无需退出全屏。

---

## 5. 异常处理与边界防护

1. **Mac 睡眠开盖**：
   - 依赖 `targetEndTime` 计算。若休眠 30 分钟醒来，检测到 `remainingSeconds == 0`，自动平滑结算该番茄，避免累积负数或死循环。
2. **键盘退出无死角**：
   - 在全屏容器通过 `.onKeyPress(.escape)` 拦截 ESC 键，并在窗口层增加局部事件监控兜底，确保任何焦点下敲击 ESC 均可立即返回工作台。
3. **数据跨天清理**：
   - 每次计时与加载时校验上次记录日期字符串（`yyyy-MM-dd`）。若与当前日期不符，今日专注时长与番茄数自动归零重新开始。

---

## 6. 验证与验收标准

1. **编译构建**：`swift build` 无错误、无警告；
2. **状态机流转**：
   - 专注（25m）➔ 结束音效 + 引导短休（5m）；
   - 4 轮专注完成后 ➔ 引导进入长休（15m）；
3. **全屏沉浸体验**：
   - 侧边栏按钮一键展开，ESC 秒级退出；
   - 2.5 秒无操作自动隐藏控件，鼠标滑动立刻唤醒；
   - 翻页时钟与呼吸极简双模无缝切换；
4. **数据持久化**：
   - 退出应用重启后，今日累计专注时间与番茄数正常保留。
