# CountDown 体验与架构全面优化实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 基于 DESIGN.md 与最新需求，全面优化 CountDown 倒数日小组件：菜单栏常驻展示、消除全量重绘性能瓶颈、二十四节气与农历精确推算、三合一顶部胶囊面板、年月快速选择、日期沙盒联动闭环、自然语言速录与多分类、卡片视觉与编辑能力、全状态持久化。

**Architecture:** 
- 将 `MenuBarExtra` 作为核心系统常驻交互入口，精简主窗口内的覆盖式 Overlay；
- 重构数据与视图状态绑定，稳定日历网格 ID 并解耦秒表时钟，消除每秒 42 个单元格的重绘开销；
- 扩展数据模型与业务算法（寿星公式节气推算、农历按年重复、动态整数里程碑测算）；
- 升级右侧栏为「倒数日 / 待办 / 专注计时」三合一胶囊控制器，并打通左侧日历底栏沙盒的一键双向联动。

**Tech Stack:** macOS 14+, SwiftUI, AppKit, Combine, Foundation (Calendar / Chinese Calendar)

**Spec:** [DESIGN.md](file:///Users/liyuteng/Documents/MyAPPs/CountDown/DESIGN.md)

## Global Constraints
- 纯原生 SwiftUI / AppKit 实现，无需第三方外部依赖；
- 严格遵循 macOS 14+ 视觉规范与 SF Pro / SF Rounded 排版；
- 遵循极简毛玻璃美学与双栏比例。

---

### Task 1: 核心数据模型升级与性能基础建设 (Models & Performance Foundation)

**Files:**
- Modify: `CountDown/Sources/CountDown/Models/CountdownModels.swift`

**Interfaces:**
- `EventCategory`: 扩充 `.all`, `.pinned`, `.work`, `.anniversary`, `.solar`, `.holiday`, `.custom`
- `CalendarDayItem`: `id: String` (稳定格式如 `"2026-11-02"`), 增加 `allTodosCompleted: Bool`
- `CalendarWeekRow`: `id: String` (稳定格式如 `"2026-W45"`)
- `TodoPriority`: 新增 `high`, `medium`, `low`
- `CountdownEvent`: 动态里程碑 `formattedMilestoneSubtitle() -> String`, 修复重复周期的 `progress(at:)`

- [ ] **Step 1: 修改 CountdownModels.swift 扩充分类、待办优先级与稳定 ID**
- [ ] **Step 2: 修正 CountdownEvent 的里程碑动态计算与跨年循环进度百分比**
- [ ] **Step 3: 运行 `build.sh` 验证编译**

---

### Task 2: 节气天文公式与农历重复算法重构 (Services / LunarCalendarHelper)

**Files:**
- Modify: `CountDown/Sources/CountDown/Services/LunarCalendarHelper.swift`

**Interfaces:**
- `LunarCalendarHelper.solarTerm(for date: Date) -> String?`: 使用寿星公式经验通式计算 2000-2099 年节气精确公历日期
- `LunarCalendarHelper.nextLunarDate(lunarMonth: Int, lunarDay: Int, isLeap: Bool, referenceDate: Date) -> Date`: 农历重复下一个目标日推算
- 复用静态共享的 `DateFormatter` 缓存

- [ ] **Step 1: 实现精准二十四节气计算与农历重复推算算法**
- [ ] **Step 2: 添加日期格式化单例缓存**
- [ ] **Step 3: 运行 `build.sh` 验证编译**

---

### Task 3: 状态管理 ViewModel 架构重构与性能解耦 (ViewModels / WorkbenchStore)

**Files:**
- Modify: `CountDown/Sources/CountDown/ViewModels/WorkbenchStore.swift`

**Interfaces:**
- `SidebarMainTab`: 增加 `.focusTimer`，支持三合一胶囊切换
- 解耦 `liveClockText`，将实时秒表与 `generateMonthGrid()` 分离，缓存当前月网格
- 增加用户偏好全面持久化（深浅色、周数、工作日、置顶状态等）
- 增加专注计时多档位（15m / 25m / 45m）与统计
- 增加自然语言速录解析函数 `parseNaturalLanguageInput(_ input: String) -> (title: String, date: Date?, category: EventCategory)`
- 增加编辑倒数日 `updateCountdown(...)` 与编辑待办接口
- 移除窗口内 Overlay 浮层标志，强化菜单栏支持

- [ ] **Step 1: 升级 Store 状态，增加三合一 Tab、多档番茄钟与缓存逻辑**
- [ ] **Step 2: 增加自然语言解析、编辑事件与待办过滤逻辑**
- [ ] **Step 3: 运行 `build.sh` 验证编译**

---

### Task 4: 左侧日历栏交互增强与沙盒闭环 (Views / LeftCalendarPane)

**Files:**
- Modify: `CountDown/Sources/CountDown/Views/LeftCalendarPane.swift`

**Interfaces:**
- 年月标题胶囊点击弹出年月选择 Popover (`MonthYearPickerPopover`)
- 单元格渲染：支持当日待办全部完成时显示绿色实心圆点，未完成显示蓝色圆环，事件彩色点保持对应
- 底部沙盒测算栏：当选中非今天时，增加 `[＋设为倒数日]` 和 `[＋设为待办]` 快捷操作按钮，点击直接切换到右栏并预填该日期

- [ ] **Step 1: 编写年月快速选择 Popover 并在 headerBar 中接入**
- [ ] **Step 2: 升级 CalendarDayCellView 的小圆点状态渲染与悬停动效**
- [ ] **Step 3: 完善 footerBar 沙盒测算栏的快捷添加闭环按钮**
- [ ] **Step 4: 运行 `build.sh` 验证编译**

---

### Task 5: 右侧栏三合一胶囊与卡片/待办深度体验优化 (Views / RightSidebarPane)

**Files:**
- Modify: `CountDown/Sources/CountDown/Views/RightSidebarPane.swift`

**Interfaces:**
- 顶部升级为 `[⏳ 倒数日 | ☑️ 待办 | 🔥 计时]` 三合一胶囊
- 增加完整的「专注计时」视图面板（大表盘、多档切换、今日专注累计）
- 倒数日卡片 `CountdownCardRow`：悬停时不隐藏天数，置顶卡片增加置顶角标，提供编辑与海报按钮
- 添加倒数日面板：支持分类选择、自然语言速录提示、公历/农历重复选择
- 待办面板：增加「全部 / 仅选中日期」切换与优先级选择
- 支持倒数日编辑 Sheet / Popover

- [ ] **Step 1: 实现三合一分段与完整的专注计时 Tab 面板**
- [ ] **Step 2: 重构倒数日添加框，支持自然语言解析、分类选择和农历重复**
- [ ] **Step 3: 升级 CountdownCardRow：保持悬停天数常驻、增加置顶视觉徽章与编辑功能**
- [ ] **Step 4: 完善待办面板的日期过滤与优先级设置**
- [ ] **Step 5: 运行 `build.sh` 验证编译**

---

### Task 6: 菜单栏常驻与主窗口容器深度打磨 (PosterAndMenuBarViews & CountDownApp)

**Files:**
- Modify: `CountDown/Sources/CountDown/Views/PosterAndMenuBarViews.swift`
- Modify: `CountDown/Sources/CountDown/CountDownApp.swift`

**Interfaces:**
- 移除主窗口内遮挡底部的悬浮 Overlay 胶囊
- 强化 macOS `MenuBarExtra`：菜单栏标题动态显示最近倒数日与番茄钟秒表；弹窗支持一键激活/重新唤醒主窗口
- 海报工坊保持可用并优化导出体验

- [ ] **Step 1: 移除 CountDownApp.swift 中的 floatingPillOverlay，整理窗口布局**
- [ ] **Step 2: 完善 MenuBarExtra Popover 的唤起逻辑与番茄钟快捷联动**
- [ ] **Step 3: 运行 `build.sh` 验证编译，启动测试验证**

---

### Task 7: Web 原型同步与综合验证

**Files:**
- Modify: `CountDown/prototype.html`

- [ ] **Step 1: 同步原型 HTML 中的三合一胶囊、动态里程碑与优化后的卡片悬停逻辑**
- [ ] **Step 2: 整体重新编译 App，验证无编译告警与性能运行表现**
