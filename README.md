<p align="center">
  <img src="Resources/AppIcon.png" alt="CountDown App Icon" width="112" />
</p>

<h1 align="center">CountDown 倒数日历</h1>

<p align="center">
  一款原生 macOS 倒数日历与专注工作台，基于 SwiftUI、AppKit 与 WidgetKit 构建，零第三方外部依赖。
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B-111111?style=flat-square" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" />
  <a href="https://github.com/lyt04919/CountDown/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/lyt04919/CountDown/ci.yml?style=flat-square&label=CI" /></a>
</p>

---

## 四套视觉风格 UI 预览

项目通过统一设计 Token（[`AppDesignTheme.swift`](Sources/CountDown/Models/AppDesignTheme.swift)）驱动颜色、材质、圆角、边框与字体，内置 **4 套可随时切换的界面风格**：

<table>
  <tr>
    <td width="50%" align="center">
      <strong>暖纸书卷（默认 · editorialPaper）</strong><br />
      <img src="docs/screenshots/style-editorial-paper.png" alt="暖纸书卷风格预览" width="100%" /><br />
      <sub>仿手工暖纸底色、陶土红点缀与衬线排版</sub>
    </td>
    <td width="50%" align="center">
      <strong>Butter Hatch（手账排线 · butterHatch）</strong><br />
      <img src="docs/screenshots/style-butter-hatch.png" alt="Butter Hatch 风格预览" width="100%" /><br />
      <sub>奶油纸本、波浪分割线、书签装饰与粗线手账边框</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <strong>Native（原生光感 · native）</strong><br />
      <img src="docs/screenshots/style-native.png" alt="Native 风格预览" width="100%" /><br />
      <sub>雾蓝琥珀氛围背景、磨砂玻璃面板与极简数字</sub>
    </td>
    <td width="50%" align="center">
      <strong>Basalt Period（玄武岩 · basaltPeriod）</strong><br />
      <img src="docs/screenshots/style-basalt-period.png" alt="Basalt Period 风格预览" width="100%" /><br />
      <sub>冷灰纸底、玄武岩黑卡、无影白石与句号标题风格</sub>
    </td>
  </tr>
</table>

### 浅色与深色模式

4 套风格均原生支持浅色与深色两套配色，可在窗口左下角一键切换（以下以默认「暖纸书卷」为例）：

<table>
  <tr>
    <td width="50%" align="center">
      <strong>浅色模式</strong><br />
      <img src="docs/screenshots/style-editorial-paper.png" alt="暖纸书卷浅色模式" width="100%" />
    </td>
    <td width="50%" align="center">
      <strong>深色模式</strong><br />
      <img src="docs/screenshots/style-editorial-dark.png" alt="暖纸书卷深色模式" width="100%" />
    </td>
  </tr>
</table>

---

## 核心功能详解

### 1. 双栏工作台与月历视图

- **布局结构**：左侧为月历主体（紧凑菜单栏窗口与展开后的完整双栏工作台共用一套视图逻辑），右侧为可折叠的功能面板（支持「日程 / 倒数日 / 待办 / 计时」四个主标签切换）。
- **顶部状态栏**：支持左右箭头与月份下拉快速跳转、一键回到「今天」，并常驻显示当前实时时钟、日期与星期。
- **农历、节气与节假日**：内置 [`LunarCalendarHelper.swift`](Sources/CountDown/Services/LunarCalendarHelper.swift) 与 [`ChinaHolidayService.swift`](Sources/CountDown/Services/ChinaHolidayService.swift)，在月历单元格内直接标注农历日期、二十四节气（如大雪、冬至、小寒）、常见节日以及法定节假日「休」角标。
- **周数与日程指示**：支持显示周数（如第 49–53 周），日期下方以彩色圆点提示当日关联的日程或事件。
- **底栏快捷操作**：一键切换深浅色、快捷新增「倒数日」与「待办」，并以进度条实时展示年度已过百分比。

### 2. 倒数日与进度追踪

- **多维度分类筛选**：内置「全部 / 置顶 / 工作 / 纪念日 / 节气 / 节日 / 自定义」7 个分类标签。
- **公历与农历重复**：创建与编辑倒数日时支持选择公历或农历按年重复计算。
- **检索与查看**：支持关键词搜索、排序切换以及「自然日 / 工作日」显示模式切换；每张卡片同时呈现目标日期、剩余自然日、工作日天数与进度条。
- **详情与分享海报**：点击卡片可查看事件详情与里程碑记录；右上角提供海报入口，可将重要倒数日生成卡片海报分享。

### 3. 日程、待办与苹果生态双向同步

- **系统日历与提醒事项集成**：通过 [`SystemEventService.swift`](Sources/CountDown/Services/SystemEventService.swift) 调用 macOS EventKit 读取并同步系统「日历」日程与「提醒事项」待办（首次使用需在系统弹窗中授予日历/提醒事项权限）。
- **同步账本与规划器**：采用 [`AppleSyncLedger.swift`](Sources/CountDown/Services/AppleSyncLedger.swift) 记录同步状态，并由 [`AppleSyncPlanner.swift`](Sources/CountDown/Services/AppleSyncPlanner.swift) 计算同步差异，相关同步逻辑由 [`AppleSyncTests.swift`](Tests/AppleSyncTests.swift) 覆盖验证。
- **回跳链接**：同步到系统日历与提醒事项的条目会写入 `countdown://` 深链，方便从系统应用中一键回到 CountDown 对应界面。

### 4. 待办管理

- 独立「待办」标签支持创建、编辑、完成与删除待办事项。
- 支持将待办事项关联到当前专注番茄钟，并提供本地提醒通知管理。

### 5. 专注番茄钟、翻页时钟与禅模式

- **工作台底部快捷条**：在日历/倒数日界面底部常驻「专注番茄钟」控制条，默认 45 分钟，可一键开始或进入计时面板。
- **计时与禅模式**：独立「计时」标签支持专注/短休/长休阶段切换，内置多种翻页时钟皮肤/主题（[`ZenClockTheme.swift`](Sources/CountDown/Models/ZenClockTheme.swift)）与全屏禅模式界面（[`ZenModeOverlayView.swift`](Sources/CountDown/Views/Components/ZenModeOverlayView.swift)）。

### 6. 菜单栏常驻与 macOS 桌面小组件

- **菜单栏应用**：采用 `LSUIElement` 常驻菜单栏运行，支持窗口置顶、多种菜单栏标题样式、自定义模板以及开机自启（[`LaunchAtLoginService.swift`](Sources/CountDown/Services/LaunchAtLoginService.swift)）。
- **WidgetKit 桌面小组件**：独立扩展 [`CountDownWidget.swift`](Sources/CountDownWidget/CountDownWidget.swift) 支持展示专注倒数日、今日待办与月历视图，点击即可通过深链直达主应用对应位置。
- **共享存储**：主应用与小组件通过 App Group（`group.com.liyuteng.CountDown`）共享 `widget_data.json`，并以 `Application Support/CountDown` 作为兜底与主状态目录，支持历史目录自动迁移。

### 7. URL Scheme 深链

项目注册了 `countdown://` 协议，支持以下跳转路径：

| 链接 | 行为 |
| :--- | :--- |
| `countdown://open` | 唤起主应用窗口 |
| `countdown://todo` | 打开并定位到「待办」面板 |
| `countdown://event/<id>` | 定位到指定 UUID 的倒数日事件 |
| `countdown://date/<yyyy-MM-dd>` | 定位到月历中指定日期 |

---

## 系统要求

- macOS 14.0 或更高版本
- Xcode Command Line Tools（提供 `swiftc`）

---

## 快速构建与运行

```bash
git clone https://github.com/lyt04919/CountDown.git
cd CountDown
./build.sh
open CountDown.app
```

`build.sh` 会自动完成以下步骤：

1. 编译主程序 `CountDown.app` 与桌面小组件扩展 `CountDownWidgetExtension.appex`
2. 递增 `CountDown.app/Contents/Info.plist` 中的构建号 `CFBundleVersion`
3. 使用 ad-hoc 方式进行本地签名（`codesign --sign -`）
4. 通过 `pluginkit` 与 `lsregister` 注册桌面小组件及应用图标
5. 运行 `AppleSyncTests` 单元测试与 `UIGuardTests` 界面/主题规范守卫测试

> **关于 Gatekeeper 提示**：本项目构建脚本默认使用 ad-hoc 本地签名。如果你下载了他人打包的 `CountDown.app` 且首次打开被系统拦截，可在终端执行：
>
> ```bash
> xattr -dr com.apple.quarantine /path/to/CountDown.app
> ```

> **Fork 后并存安装说明**：仓库默认使用 `com.liyuteng.CountDown` 作为 Bundle ID 与 App Group 命名空间（位于 `CountDown.app/Contents/Info.plist`、`build.sh`、`Sources/CountDown/Models/WidgetDataPayload.swift` 和 `Sources/CountDownWidget/CountDownWidget.swift`）。如需在同一台 Mac 上与原版并存安装，请一并替换这些标识符。

---

## 项目结构

```text
CountDown/
├── Sources/
│   ├── CountDown/                 # 主应用
│   │   ├── Models/                # 数据模型、视觉风格 Token、Widget 载荷
│   │   ├── Services/              # 农历、节假日、EventKit 同步、开机自启
│   │   ├── ViewModels/            # WorkbenchStore 状态与持久化管理
│   │   └── Views/                 # 双栏视图、海报、菜单栏、翻页时钟与禅模式
│   └── CountDownWidget/           # macOS WidgetKit 桌面小组件扩展
├── Tests/
│   ├── AppleSyncTests.swift       # 日历与提醒事项同步逻辑单元测试
│   └── UIGuardTests.swift         # 界面与主题规范守卫测试
├── Resources/                     # 应用图标（AppIcon.icns / AppIcon.png）
├── docs/
│   ├── screenshots/               # README 预览截图（4 套风格 + 深色模式）
│   ├── styles/                    # 视觉风格设计文档
│   └── superpowers/               # 迭代设计与实施计划
├── .github/workflows/ci.yml       # macOS CI（编译与自动测试）
├── CountDown.app/Contents/Info.plist
├── build.sh                       # 一键编译、签名、注册与测试脚本
├── Package.swift
└── DESIGN.md
```

---

## 仅运行测试

```bash
SDK_PATH="$(xcrun --show-sdk-path)"
TARGET_TRIPLE="$(uname -m)-apple-macosx14.0"
mkdir -p .build

swiftc -sdk "$SDK_PATH" -target "$TARGET_TRIPLE" \
  Sources/CountDown/Services/LunarCalendarHelper.swift \
  Sources/CountDown/Services/ChinaHolidayService.swift \
  Sources/CountDown/Models/CountdownModels.swift \
  Sources/CountDown/Models/WidgetDataPayload.swift \
  Sources/CountDown/Models/CalendarScheduleModels.swift \
  Sources/CountDown/Services/AppleSyncLedger.swift \
  Sources/CountDown/Services/AppleSyncPlanner.swift \
  Tests/AppleSyncTests.swift \
  -o .build/AppleSyncTests && ./.build/AppleSyncTests

swiftc -sdk "$SDK_PATH" -target "$TARGET_TRIPLE" \
  Sources/CountDown/Services/LunarCalendarHelper.swift \
  Sources/CountDown/Services/ChinaHolidayService.swift \
  Sources/CountDown/Models/CountdownModels.swift \
  Sources/CountDown/Models/WidgetDataPayload.swift \
  Sources/CountDown/Models/AppDesignTheme.swift \
  Tests/UIGuardTests.swift \
  -o .build/UIGuardTests && ./.build/UIGuardTests "$PWD"
```

---

## 许可证

本项目基于 [MIT License](LICENSE) 开源。
