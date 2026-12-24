<p align="center">
  <img src="Resources/AppIcon.png" alt="CountDown App Icon" width="112" />
</p>

<h1 align="center">CountDown 倒数日历</h1>

<p align="center">
  一款原生 macOS 倒数日历与专注工作台，使用 SwiftUI、AppKit 与 WidgetKit 构建，零第三方依赖。
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B-111111?style=flat-square" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" />
</p>

---

## 界面预览

![CountDown 双栏工作台：左侧月历与右侧倒数日、番茄钟面板](docs/screenshots/workbench-countdown.png)

> 左侧为月历视图（集成农历、二十四节气、节假日休/班角标与日程圆点），右侧集成「日程 / 倒数日 / 待办 / 计时」切换、分类筛选、搜索排序与底部专注番茄钟。

---

## 核心特性

### 1. 双栏日历工作台
- 左侧月历支持快速切换月份与回到「今天」，实时显示农历日期、二十四节气（如大雪、冬至、小寒）以及法定节假日「休」角标与当日进度条。
- 底部快捷入口可一键新增倒数日或待办，并支持深浅色模式切换。
- 右侧面板可折叠收起，兼顾紧凑菜单栏模式与完整主窗口模式。

### 2. 倒数日与进度追踪
- 内置「全部 / 置顶 / 工作 / 纪念日 / 节气 / 节日 / 自定义」多维度分类标签。
- 支持公历与农历按年重复、关键词搜索、排序方式切换。
- 卡片清晰展示目标日期、剩余自然日与工作日天数，以及可视化进度条。

### 3. 日程、待办与苹果生态同步
- 基于 EventKit 读取与同步系统「日历」日程及「提醒事项」待办（首次使用时需授予系统权限）。
- 支持 `countdown://` 深链跳转：
  - `countdown://open`：打开主应用
  - `countdown://todo`：直达待办面板
  - `countdown://event/<id>`：定位指定倒数日事件
  - `countdown://date/<yyyy-MM-dd>`：定位指定日期

### 4. 专注番茄钟与禅模式
- 工作台底部内置专注番茄钟，可随时开始倒计时。
- 提供独立「计时」标签、翻页时钟组件与全屏禅模式界面，减少桌面干扰。

### 5. 多套视觉风格与桌面小组件
内置 4 套界面风格，均支持浅色与深色模式：

| 风格 | 说明 |
| :--- | :--- |
| **暖纸书卷**（默认） | 仿手工暖纸、陶土红点缀与衬线排版 |
| **Butter Hatch** | 奶油纸本、粗衬线、错位黄油色与波浪线 |
| **Native** | 雾蓝琥珀大气、磨砂玻璃面板与极简数字 |
| **Basalt Period** | 冷灰纸 × 玄武岩黑卡、无影白石与句号标题 |

同时提供 macOS **WidgetKit 桌面小组件**，可在桌面直接查看专注倒数日、今日待办与月历视图，点击即可通过深链直达对应内容。

### 6. 菜单栏常驻与分享海报
- 默认作为菜单栏常驻应用运行（支持可选开机自启）。
- 内置倒数日分享海报生成视图，方便导出重要纪念日卡片。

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

`build.sh` 会自动完成以下流程：

1. 编译主程序 `CountDown.app` 与桌面小组件扩展 `CountDownWidgetExtension.appex`
2. 递增 `CountDown.app/Contents/Info.plist` 中的构建号 `CFBundleVersion`
3. 使用 ad-hoc 方式进行本地签名（`codesign --sign -`）
4. 注册桌面小组件到 macOS
5. 运行 `AppleSyncTests` 单元测试与 `UIGuardTests` 界面/主题守卫测试

> **关于预编译包与 Gatekeeper 提示**：本地构建脚本默认使用 ad-hoc 签名。如果从 Release 下载打包好的 `CountDown.app` 并在首次打开时被系统拦截，可在终端执行：
>
> ```bash
> xattr -dr com.apple.quarantine /path/to/CountDown.app
> ```

> **Fork 后并存安装说明**：仓库默认使用 `com.liyuteng.CountDown` 作为 Bundle ID 与 App Group 命名空间（位于 `CountDown.app/Contents/Info.plist`、`build.sh`、`Sources/CountDown/Models/WidgetDataPayload.swift` 和 `Sources/CountDownWidget/CountDownWidget.swift`）。如需在同一台 Mac 上与原版同时安装，请一并替换这些标识符。

---

## 项目结构

```text
CountDown/
├── Sources/
│   ├── CountDown/                 # 主应用（Models / Services / ViewModels / Views）
│   └── CountDownWidget/           # macOS WidgetKit 桌面小组件
├── Tests/
│   ├── AppleSyncTests.swift       # 日历与提醒事项同步逻辑单元测试
│   └── UIGuardTests.swift         # 界面与主题规范守卫测试
├── Resources/                     # 应用图标（AppIcon.icns / AppIcon.png）
├── docs/
│   ├── screenshots/               # README 预览截图
│   ├── styles/                    # 视觉风格参考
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
