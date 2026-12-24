import SwiftUI
import AppKit

// MARK: - 沉浸式番茄钟专注面板（主窗口右侧栏与电脑顶部菜单栏常驻浮窗完全复用）
struct FocusTimerPanelView: View {
    @ObservedObject var store: WorkbenchStore
    var isCompact: Bool = false
    var showZenModeButton: Bool = true
    var showOverviewSwitch: Bool = false
    var onSwitchToOverview: (() -> Void)? = nil

    @Environment(\.appTheme) private var theme
    @State private var iconPulse: Bool = false
    @Namespace private var presetNamespace

    // 常用直接专注时长选项（分钟）
    private let presetMinutes: [Int] = [15, 25, 45, 60]

    private var themeColor: Color {
        switch theme.style {
        case .editorialPaper:
            return Color(hex: store.currentPomodoroPhase.themeColorHex)
        case .butterHatch:
            return store.currentPomodoroPhase == .focus ? theme.inkPrimary : theme.positive
        case .native:
            return theme.accent
        case .basaltPeriod:
            return theme.inkPrimary
        }
    }

    private var phaseStatusText: String {
        if store.isFocusRunning {
            return store.currentPomodoroPhase == .focus ? "专注中" : "\(store.currentPomodoroPhase.rawValue)中"
        }
        if store.focusRemainingSeconds <= 0 || store.focusCompletedCelebration {
            return store.currentPomodoroPhase == .focus ? "专注已完成" : "休息结束"
        }
        if store.focusRemainingSeconds < store.currentPhaseTotalSeconds {
            return "已暂停"
        }
        return store.currentPomodoroPhase == .focus ? "准备专注" : "准备\(store.currentPomodoroPhase.rawValue)"
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. 顶部操作区：时长直选 / 阶段徽章 + 沉浸全屏入口
            topHeaderSection
                .padding(.bottom, isCompact ? 6 : 8)

            // 1.5 当前关联待办条（有绑定待办时展示，可一键完成或取消关联）
            if let linkedTodo = store.linkedFocusTodo {
                linkedTodoBanner(linkedTodo)
                    .padding(.bottom, isCompact ? 4 : 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Spacer(minLength: 2)

            // 2. 核心大表盘与上下文控制按钮
            VStack(spacing: isCompact ? 14 : 18) {
                circleTimerDial
                controlButtonsView
            }

            Spacer(minLength: 2)

            // 3. 底部状态（今日番茄数/分钟 + 轮次点阵 + 快捷返回）
            bottomFooterSection
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            updateIconPulse(running: store.isFocusRunning)
        }
        .onChange(of: store.isFocusRunning) { _, running in
            updateIconPulse(running: running)
        }
    }

    private func updateIconPulse(running: Bool) {
        if running {
            iconPulse = false
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                iconPulse = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                iconPulse = false
            }
        }
    }

    // MARK: - 顶部：时长快速切换（专注态）或 阶段提示（休息态） + 全屏入口
    private var topHeaderSection: some View {
        HStack(spacing: 8) {
            if store.currentPomodoroPhase == .focus {
                // 直觉时长选择器 [ 15m | 25m | 45m | 60m ]
                HStack(spacing: 3) {
                    ForEach(presetMinutes, id: \.self) { mins in
                        let isSel = store.selectedFocusMinutes == mins
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.resetFocusTimer(minutes: mins)
                            }
                        }) {
                            Text("\(mins)m")
                                .font(.system(size: isCompact ? 11 : 11.5, weight: isSel ? .semibold : .medium))
                                .foregroundStyle(isSel ? theme.onAccent : theme.inkSecondary)
                                .padding(.horizontal, isCompact ? 7.5 : 9.5)
                                .padding(.vertical, 4.5)
                                .background {
                                    if isSel {
                                        Capsule()
                                            .fill(themeColor)
                                            .matchedGeometryEffect(id: "focusPresetPill", in: presetNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.tactile)
                        .help("设置为 \(mins) 分钟专注")
                    }
                }
                .padding(3)
                .background(Capsule().fill(theme.pillInactive))
                .capsuleBorder(theme.hairline, lineWidth: 0.8)
            } else {
                // 休息阶段徽章
                HStack(spacing: 5) {
                    Image(systemName: store.currentPomodoroPhase.icon)
                        .font(.system(size: 10.5, weight: .bold))
                    Text("\(store.currentPomodoroPhase.rawValue) · \(store.currentPomodoroPhase.defaultMinutes)m")
                        .font(.system(size: isCompact ? 11 : 11.5, weight: .bold))
                }
                .foregroundStyle(themeColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(themeColor.opacity(0.12)))
                .capsuleBorder(themeColor.opacity(0.28), lineWidth: 0.8)
            }

            Spacer(minLength: 4)

            if showZenModeButton {
                // 全屏沉浸 (Zen Mode) 入口按钮
                Button(action: {
                    ZenWindowManager.shared.show(store: store)
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 10, weight: .bold))
                        Text("沉浸全屏")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(themeColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(themeColor.opacity(0.12)))
                    .capsuleBorder(themeColor.opacity(0.28), lineWidth: 0.8)
                }
                .buttonStyle(.tactile)
                .help("进入全屏沉浸专注模式 (按 ESC 退出)")
            }
        }
        .padding(.horizontal, 2)
    }

    // MARK: - 当前关联待办条
    private func linkedTodoBanner(_ todo: TodoItem) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "target")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(themeColor)

            Text(todo.title)
                .font(.system(size: isCompact ? 11 : 11.5, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            Button(action: {
                store.markLinkedFocusTodoCompleted()
            }) {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.onPositive)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(theme.positive))
            }
            .buttonStyle(.plain)
            .help("完成并取消关联该待办")

            Button(action: {
                withAnimation(.easeOut(duration: 0.2)) {
                    store.unlinkFocusTodo()
                }
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(theme.inkSecondary)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(theme.pillInactive))
            }
            .buttonStyle(.plain)
            .help("取消关联待办")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(theme.surface())
        )
        .capsuleBorder(themeColor.opacity(0.32), lineWidth: 1)
        .padding(.horizontal, 2)
    }

    // MARK: - 大号番茄钟动态表盘
    private var circleTimerDial: some View {
        let hasLinked = store.linkedFocusTodo != nil
        let circleSize: CGFloat = isCompact ? (hasLinked ? 156 : 168) : (hasLinked ? 174 : 186)
        let strokeWidth: CGFloat = isCompact ? 7.5 : 8.5

        return ZStack {
            Circle()
                .stroke(theme.hairline, lineWidth: strokeWidth)
                .frame(width: circleSize, height: circleSize)

            let totalSec = Double(store.currentPhaseTotalSeconds)
            let leftSec = Double(store.focusRemainingSeconds)
            let progress = min(1.0, max(0.0, 1.0 - (leftSec / totalSec)))

            Circle()
                .trim(from: 0.0, to: CGFloat(progress))
                .stroke(
                    themeColor,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: circleSize, height: circleSize)
                .animation(
                    store.isFocusRunning
                        ? .linear(duration: 0.95)
                        : .spring(response: 0.28, dampingFraction: 0.85),
                    value: progress
                )

            // 表盘内部衬线计时信息
            VStack(spacing: isCompact ? 4 : 6) {
                Image(systemName: store.currentPomodoroPhase.icon)
                    .font(.system(size: isCompact ? 20 : 23, weight: .semibold))
                    .foregroundStyle(themeColor)
                    .scaleEffect(store.isFocusRunning && iconPulse ? 1.08 : 1.0)

                Text(store.formattedFocusTimer)
                    .font(theme.numberFont(size: isCompact ? 34 : 42, weight: .bold))
                    .foregroundStyle(theme.inkPrimary)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy(duration: 0.2), value: store.focusRemainingSeconds)

                Text(phaseStatusText)
                    .font(.system(size: isCompact ? 11 : 11.5, weight: .medium))
                    .foregroundStyle(store.focusCompletedCelebration ? themeColor : theme.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(
                            store.focusCompletedCelebration
                                ? themeColor.opacity(0.14)
                                : theme.pillInactive
                        )
                    )
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - 上下文极简控制按钮组
    @ViewBuilder
    private var controlButtonsView: some View {
        if store.currentPomodoroPhase == .focus && store.focusCompletedCelebration {
            // 专注刚完成：引导进入短休/长休，或直接下一轮
            let nextBreak = store.nextBreakPhase
            let breakColor = Color(hex: nextBreak.themeColorHex)
            HStack(spacing: isCompact ? 10 : 12) {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.startBreakPhase()
                    }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: nextBreak.icon)
                            .font(.system(size: isCompact ? 11.5 : 12.5, weight: .bold))
                        Text("开始\(nextBreak.rawValue) (\(nextBreak.defaultMinutes)m)")
                            .font(.system(size: isCompact ? 12.5 : 13.5, weight: .bold))
                    }
                    .foregroundStyle(theme.style == .editorialPaper ? .white : theme.onPositive) // fixed-dark-surface
                    .padding(.horizontal, isCompact ? 16 : 20)
                    .padding(.vertical, isCompact ? 8 : 9.5)
                    .background(Capsule().fill(theme.style == .editorialPaper ? breakColor : theme.positive))
                    .shadow(color: breakColor.opacity(0.32), radius: 8, y: 2)
                }
                .buttonStyle(.tactile)

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.startNextFocusRound(autoStart: true)
                    }
                }) {
                    Text("下一轮")
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(.horizontal, isCompact ? 12 : 14)
                        .padding(.vertical, isCompact ? 8 : 9.5)
                        .background(Capsule().fill(theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .help("跳过休息，直接开始下一轮 \(store.selectedFocusMinutes) 分钟专注")
            }
        } else if store.currentPomodoroPhase != .focus {
            // 休息阶段
            if store.focusRemainingSeconds <= 0 || store.focusCompletedCelebration {
                let focusColor = Color(hex: PomodoroPhase.focus.themeColorHex)
                HStack(spacing: isCompact ? 10 : 12) {
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.startNextFocusRound(autoStart: true)
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: isCompact ? 12 : 13, weight: .bold))
                            Text("开始下一轮专注")
                                .font(.system(size: isCompact ? 12.5 : 13.5, weight: .bold))
                        }
                        .foregroundStyle(theme.style == .native ? theme.onPrimaryButton : theme.onAccent)
                        .padding(.horizontal, isCompact ? 18 : 22)
                        .padding(.vertical, isCompact ? 8 : 9.5)
                        .background(Capsule().fill(theme.style == .native ? theme.primaryButtonFill : theme.accent))
                        .shadow(color: focusColor.opacity(0.32), radius: 8, y: 2)
                    }
                    .buttonStyle(.tactile)
                }
            } else {
                HStack(spacing: isCompact ? 10 : 12) {
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.toggleFocusTimer()
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: store.isFocusRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: isCompact ? 12 : 13, weight: .bold))
                            Text(store.isFocusRunning ? "暂停" : "继续休息")
                                .font(.system(size: isCompact ? 13 : 14, weight: .bold))
                        }
                        .foregroundStyle(theme.style == .native ? theme.onPrimaryButton : theme.onAccent)
                        .padding(.horizontal, isCompact ? 20 : 24)
                        .padding(.vertical, isCompact ? 8 : 9.5)
                        .background(Capsule().fill(theme.style == .native ? theme.primaryButtonFill : themeColor))
                        .shadow(color: themeColor.opacity(0.32), radius: 8, y: 2)
                    }
                    .buttonStyle(.tactile)

                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.returnToFocusPhase(autoStart: false)
                        }
                    }) {
                        Text("结束休息")
                            .font(.system(size: isCompact ? 12 : 12.5, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)
                            .padding(.horizontal, isCompact ? 11 : 13)
                            .padding(.vertical, isCompact ? 8 : 9.5)
                            .background(Capsule().fill(theme.pillInactive))
                    }
                    .buttonStyle(.tactile)
                    .help("提前结束休息，回到专注模式")
                }
            }
        } else {
            // 常规专注态（保持极简：开始/继续/暂停 + 重置）
            HStack(spacing: isCompact ? 12 : 16) {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.toggleFocusTimer()
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: store.isFocusRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: isCompact ? 12 : 13, weight: .bold))
                        Text(
                            store.isFocusRunning
                                ? "暂停"
                                : (store.focusRemainingSeconds < store.currentPhaseTotalSeconds ? "继续专注" : "开始专注")
                        )
                        .font(.system(size: isCompact ? 13 : 14, weight: .bold))
                    }
                    .foregroundStyle(theme.style == .native ? theme.onPrimaryButton : theme.onAccent)
                    .padding(.horizontal, isCompact ? 22 : 26)
                    .padding(.vertical, isCompact ? 8 : 10)
                    .background(Capsule().fill(theme.style == .native ? theme.primaryButtonFill : themeColor))
                    .shadow(color: themeColor.opacity(0.32), radius: 8, y: 2)
                }
                .buttonStyle(.tactile)

                // 重置按钮（记忆当前选中的专注分钟数）
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.resetFocusTimer()
                    }
                }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: isCompact ? 34 : 38, height: isCompact ? 34 : 38)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .help("重置为 \(store.selectedFocusMinutes) 分钟")
            }
        }
    }

    // MARK: - 底部常驻状态（今日番茄数/分钟 + 4轮指示点 + 快捷跳转）
    private var bottomFooterSection: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
                .padding(.bottom, isCompact ? 6 : 8)

            HStack(spacing: AppThemeTokens.Spacing.sm) {
                HStack(spacing: AppThemeTokens.Spacing.xs) {
                    Image(systemName: "timer")
                        .font(.system(size: isCompact ? 10 : 10.5, weight: .semibold))
                        .foregroundStyle(themeColor)
                    Text("\(store.todayPomodoroCount)")
                        .contentTransition(.numericText())
                }
                .font(.system(size: isCompact ? 11 : 11.5, weight: .bold))
                .foregroundStyle(theme.inkPrimary)

                Text("· \(store.focusTotalMinutesToday) 分钟")
                    .font(.system(size: isCompact ? 11 : 11.5, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)

                // 4 轮番茄循环点阵
                HStack(spacing: 3.5) {
                    ForEach(1...4, id: \.self) { idx in
                        let isLongBreakAllDone = (store.currentPomodoroPhase == .longBreak)
                        let isDone = isLongBreakAllDone || (idx < store.currentCycleIndex)
                        let isCurrent = !isLongBreakAllDone && (idx == store.currentCycleIndex)
                        Circle()
                            .fill(
                                isDone
                                    ? themeColor
                                    : (isCurrent ? themeColor.opacity(store.isFocusRunning ? 0.65 : 0.35) : theme.pillInactive)
                            )
                            .frame(width: 5, height: 5)
                    }
                }
                .padding(.leading, 4)
                .help("4 轮专注后进入 15 分钟长休（当前第 \(store.currentCycleIndex)/4 轮）")

                Spacer()

                if showOverviewSwitch {
                    Button(action: {
                        onSwitchToOverview?()
                    }) {
                        HStack(spacing: 2) {
                            Text("返回倒数日")
                                .font(.system(size: 11, weight: .medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .foregroundStyle(theme.inkSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.pillInactive))
                    }
                    .buttonStyle(.tactile)
                    .help("返回倒数日与待办清单")
                }
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, isCompact ? 2 : 6)
    }
}
