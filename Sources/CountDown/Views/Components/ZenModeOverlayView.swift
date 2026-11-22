import SwiftUI
import AppKit

// MARK: - 呼吸暗黑极简皮肤 (Minimalist Dark)
struct MinimalistDarkTimerView: View {
    @ObservedObject var store: WorkbenchStore
    var size: CGFloat = 420
    var theme: ZenClockTheme = .carbonDark
    @State private var isBreathing: Bool = false

    private var statusText: String {
        if store.isFocusRunning {
            return store.currentPomodoroPhase == .focus ? "保持深度心流..." : "放松身心，稍作休息..."
        }
        if store.focusRemainingSeconds <= 0 || store.focusCompletedCelebration {
            return store.currentPomodoroPhase == .focus ? "专注已完成 🎉" : "休息时间结束"
        }
        if store.focusRemainingSeconds < store.currentPhaseTotalSeconds {
            return "已暂停"
        }
        return store.currentPomodoroPhase == .focus ? "准备开启专注" : "准备开始\(store.currentPomodoroPhase.rawValue)"
    }

    var body: some View {
        let totalSec = Double(store.currentPhaseTotalSeconds)
        let leftSec = Double(store.focusRemainingSeconds)
        let progress = min(1.0, max(0.0, 1.0 - (leftSec / totalSec)))

        ZStack {
            // 柔和呼吸弥散底光
            Circle()
                .fill(theme.accentColor.opacity(store.isFocusRunning ? (isBreathing ? 0.16 : 0.05) : 0.03))
                .frame(width: size * 1.15, height: size * 1.15)
                .blur(radius: size * 0.12)

            // 背景静止细圆环
            Circle()
                .stroke(Color.white.opacity(0.06), lineWidth: max(size * 0.014, 3.5))
                .frame(width: size, height: size)

            // 动态进度呼吸环
            Circle()
                .trim(from: 0.0, to: CGFloat(progress))
                .stroke(
                    LinearGradient(
                        colors: [theme.accentColor, theme.accentColor.opacity(0.65)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: max(size * 0.014, 3.5), lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size, height: size)
                .animation(
                    store.isFocusRunning
                        ? .linear(duration: 0.95)
                        : .spring(response: 0.28, dampingFraction: 0.85),
                    value: progress
                )
                .shadow(color: theme.accentColor.opacity(store.isFocusRunning ? 0.45 : 0.0), radius: 10)

            // 核心超大字号等宽时间排版
            VStack(spacing: size * 0.025) {
                HStack(spacing: 5) {
                    Image(systemName: store.currentPomodoroPhase.icon)
                        .font(.system(size: max(size * 0.038, 13), weight: .bold))
                        .foregroundStyle(theme.accentColor)

                    Text("\(store.currentPomodoroPhase.rawValue) · 第 \(store.currentCycleIndex)/4 轮")
                        .font(.system(size: max(size * 0.032, 12), weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(theme.accentColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Capsule().fill(theme.accentColor.opacity(0.14)))

                Text(store.formattedFocusTimer)
                    .font(.system(size: size * 0.28, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.textColor)
                    .monospacedDigit()
                    .contentTransition(.numericText())

                Text(statusText)
                    .font(.system(size: max(size * 0.032, 12), weight: .medium))
                    .foregroundStyle(theme.textColor.opacity(0.45))
            }
        }
        .onAppear {
            updateBreathing(running: store.isFocusRunning)
        }
        .onChange(of: store.isFocusRunning) { _, running in
            updateBreathing(running: running)
        }
    }

    private func updateBreathing(running: Bool) {
        if running {
            isBreathing = false
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                isBreathing = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.3)) {
                isBreathing = false
            }
        }
    }
}

// MARK: - 沉浸全屏容器 (Zen Mode Overlay View)
struct ZenModeOverlayView: View {
    @ObservedObject var store: WorkbenchStore
    @State private var isControlsVisible: Bool = true
    @State private var hideWorkItem: DispatchWorkItem? = nil
    @State private var keyMonitor: Any? = nil

    var body: some View {
        GeometryReader { geo in
            let screenH = geo.size.height
            // 放大时间：卡片高度按屏幕比例动态计算（230~320pt），在大屏幕上极具视觉震撼力
            let cardHeight = min(max(screenH * 0.35, 230), 320)
            let cardWidth = cardHeight * 0.618

            ZStack {
                // 1. OLED 纯黑深空背景与轻微径向渐变
                Color(hex: "#0A0A0C")
                    .ignoresSafeArea()

                RadialGradient(
                    colors: store.zenClockTheme.backgroundGradient,
                    center: .center,
                    startRadius: 80,
                    endRadius: 650
                )
                .ignoresSafeArea()

                // 2. 核心大字号时钟呈现区 (绝对居中)
                VStack(spacing: 20) {
                    if store.zenClockSkin == .flipClock {
                        // 阶段提示微胶囊（专注 / 短休 / 长休 + 轮次）
                        HStack(spacing: 5) {
                            Image(systemName: store.currentPomodoroPhase.icon)
                                .font(.system(size: 11.5, weight: .bold))
                            Text("\(store.currentPomodoroPhase.rawValue) · 第 \(store.currentCycleIndex)/4 轮")
                                .font(.system(size: 11.5, weight: .bold))
                                .tracking(1.2)
                        }
                        .foregroundStyle(store.zenClockTheme.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(store.zenClockTheme.accentColor.opacity(0.14)))
                        .opacity(isControlsVisible ? 1.0 : 0.45)
                        .animation(.easeInOut(duration: 0.3), value: isControlsVisible)

                        // 核心拟真机械大翻页时钟
                        FlipClockTimerView(
                            minutesString: store.formattedFocusMinutes,
                            secondsString: store.formattedFocusSeconds,
                            cardWidth: cardWidth,
                            cardHeight: cardHeight,
                            showLabels: false,
                            theme: store.zenClockTheme,
                            isRunning: store.isFocusRunning
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    } else {
                        // 呼吸极简大表盘 (尺寸也同步放大)
                        let dialSize = min(max(screenH * 0.5, 340), 480)
                        MinimalistDarkTimerView(store: store, size: dialSize, theme: store.zenClockTheme)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)

                // 3. 顶部微型浮动栏 (ESC 退出 + 关联待办任务)
                VStack {
                    HStack(alignment: .center) {
                        if let linked = store.linkedFocusTodo {
                            HStack(spacing: 8) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(store.zenClockTheme.accentColor)

                                Text("目标：「\(linked.title)」")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.85))
                                    .lineLimit(1)

                                Button(action: {
                                    store.markLinkedFocusTodoCompleted()
                                }) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "checkmark")
                                        Text("完成")
                                    }
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color(hex: "#10B981")))
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    store.unlinkFocusTodo()
                                }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color.white.opacity(0.65))
                                        .frame(width: 20, height: 20)
                                        .background(Circle().fill(Color.white.opacity(0.1)))
                                }
                                .buttonStyle(.plain)
                                .help("取消关联待办")
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                        }

                        Spacer()

                        // 退出全屏按钮
                        Button(action: {
                            exitZenMode()
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                Text("退出沉浸 (ESC)")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(Color.white.opacity(0.75))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .help("退出全屏沉浸模式 (按 ESC 键即可)")
                    }
                    .padding(.horizontal, 36)
                    .padding(.top, 28)
                    .opacity(isControlsVisible ? 1.0 : 0.0)
                    .animation(.easeInOut(duration: 0.35), value: isControlsVisible)

                    Spacer()
                }

                // 4. 底部极简合并式悬浮胶囊控制台 (单行一体化，闲置自动淡出隐匿)
                VStack {
                    Spacer()

                    HStack(spacing: 12) {
                        zenPhaseControls

                        // 细分隔线
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(width: 1, height: 14)

                        // 皮肤切换小胶囊 (翻页 / 呼吸)
                        Button(action: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                store.zenClockSkin = (store.zenClockSkin == .flipClock ? .minimalistDark : .flipClock)
                            }
                            pokeControls()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: store.zenClockSkin == .flipClock ? "circle" : "square.split.2x1")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(store.zenClockSkin == .flipClock ? "呼吸" : "翻页")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(Color.white.opacity(0.65))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .help("切换时钟风格")

                        // 细分隔线
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(width: 1, height: 14)

                        // 皮肤配色主题快速切换 (深空黑 / 复古米白 / 暖橙 / 赛博青 / 冷灰)
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                let all = ZenClockTheme.allCases
                                if let idx = all.firstIndex(of: store.zenClockTheme) {
                                    let next = all[(idx + 1) % all.count]
                                    store.zenClockTheme = next
                                }
                            }
                            pokeControls()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "paintpalette.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(store.zenClockTheme.accentColor)
                                Text(store.zenClockTheme.rawValue)
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(Color.white.opacity(0.75))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .help("点击切换配色主题 (当前: \(store.zenClockTheme.rawValue))")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                    .shadow(color: Color.black.opacity(0.4), radius: 16, y: 8)
                    .padding(.bottom, 38)
                    .opacity(isControlsVisible ? 1.0 : 0.0)
                    .animation(.easeInOut(duration: 0.35), value: isControlsVisible)
                }
            }
        }
        .contentShape(Rectangle())
        // 鼠标移动唤醒控制器，闲置 2.5 秒后自动隐匿
        .onContinuousHover { _ in
            pokeControls()
        }
        .onChange(of: store.focusCompletedCelebration) { _, completed in
            if completed {
                pokeControls()
            }
        }
        .onAppear {
            pokeControls()
            setupEscKeyMonitor()
        }
        .onDisappear {
            removeEscKeyMonitor()
            hideWorkItem?.cancel()
        }
    }

    @ViewBuilder
    private var zenPhaseControls: some View {
        if store.currentPomodoroPhase == .focus && store.focusCompletedCelebration {
            let nextBreak = store.nextBreakPhase
            let breakColor = Color(hex: nextBreak.themeColorHex)

            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    store.startBreakPhase()
                }
                pokeControls()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: nextBreak.icon)
                        .font(.system(size: 11, weight: .bold))
                    Text("开始\(nextBreak.rawValue) (\(nextBreak.defaultMinutes)m)")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(Capsule().fill(breakColor))
                .shadow(color: breakColor.opacity(0.4), radius: 6, y: 1.5)
            }
            .buttonStyle(.plain)

            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    store.startNextFocusRound(autoStart: true)
                }
                pokeControls()
            }) {
                Text("下一轮")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
            }
            .buttonStyle(.plain)
        } else if store.currentPomodoroPhase != .focus {
            if store.focusRemainingSeconds <= 0 || store.focusCompletedCelebration {
                let focusColor = Color(hex: PomodoroPhase.focus.themeColorHex)
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.startNextFocusRound(autoStart: true)
                    }
                    pokeControls()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("开始下一轮专注")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(focusColor))
                    .shadow(color: focusColor.opacity(0.4), radius: 6, y: 1.5)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.toggleFocusTimer()
                    }
                    pokeControls()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: store.isFocusRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(store.isFocusRunning ? "暂停" : "继续休息")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color(hex: store.currentPomodoroPhase.themeColorHex)))
                }
                .buttonStyle(.plain)

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.returnToFocusPhase(autoStart: false)
                    }
                    pokeControls()
                }) {
                    Text("结束休息")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        } else {
            // 播放 / 暂停胶囊按钮
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    store.toggleFocusTimer()
                }
                pokeControls()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: store.isFocusRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 11.5, weight: .bold))
                    Text(
                        store.isFocusRunning
                            ? "暂停"
                            : (store.focusRemainingSeconds < store.currentPhaseTotalSeconds ? "继续" : "开始")
                    )
                    .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(store.zenClockTheme.accentColor))
                .shadow(color: store.zenClockTheme.accentColor.opacity(0.4), radius: 6, y: 1.5)
            }
            .buttonStyle(.plain)

            // 重置（保留当前选中分钟数）
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    store.resetFocusTimer()
                }
                pokeControls()
            }) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help("重置为 \(store.selectedFocusMinutes) 分钟")
        }
    }

    private func pokeControls() {
        if !isControlsVisible {
            withAnimation(.easeOut(duration: 0.2)) {
                isControlsVisible = true
            }
        }
        hideWorkItem?.cancel()
        let work = DispatchWorkItem {
            withAnimation(.easeInOut(duration: 0.5)) {
                self.isControlsVisible = false
            }
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }

    private func exitZenMode() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            store.isZenModeActive = false
        }
        ZenWindowManager.shared.close()
    }

    private func setupEscKeyMonitor() {
        // 全局本地键盘拦截，按下 ESC 键秒退回
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // 53 is ESC key code on macOS
                exitZenMode()
                return nil
            }
            return event
        }
    }

    private func removeEscKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
}
