import SwiftUI
import AppKit

// MARK: - 拟真机械翻页时钟组件 (TimelineView 逐帧物理驱动 + 单数字独立翻转 + 多主题皮肤)

/// 卡片单半片视图：精准剪裁上/下半部分，结合 NSFont 光学中心补偿消除顶部留白
struct FlipFlapHalf: View {
    let text: String
    let isTop: Bool
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let cornerRadius: CGFloat
    let fontSize: CGFloat
    var theme: ZenClockTheme = .carbonDark

    private var opticalOffsetY: CGFloat {
        let nsFont = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold)
        let topSpace = nsFont.ascender - nsFont.capHeight
        let bottomSpace = -nsFont.descender
        return (bottomSpace - topSpace) / 2.0
    }

    var body: some View {
        let halfHeight = cardHeight / 2
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isTop ? cornerRadius : 0,
            bottomLeadingRadius: isTop ? 0 : cornerRadius,
            bottomTrailingRadius: isTop ? 0 : cornerRadius,
            topTrailingRadius: isTop ? cornerRadius : 0,
            style: .continuous
        )

        ZStack {
            // 主题底板（上片微受光，下片处于微暗面）
            shape.fill(
                LinearGradient(
                    colors: isTop ? theme.topCardGradient : theme.bottomCardGradient,
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                shape.strokeBorder(theme.borderColor, lineWidth: 0.8)
            )

            // 下半片在接缝下方带有上卡片投射的柔和阴影
            if !isTop {
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.42), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: max(cardHeight * 0.035, 6))
                    Spacer(minLength: 0)
                }
                .clipShape(shape)
            }

            // 核心文字：光学中心补偿 + 修长紧凑机械字体比例，饱满填充上下半片
            Text(text)
                .font(.system(size: fontSize, weight: .bold, design: .default).monospacedDigit())
                .scaleEffect(x: 0.86, y: 1.14)
                .foregroundStyle(theme.textColor)
                .offset(y: opticalOffsetY * 1.14)
                .frame(width: cardWidth, height: cardHeight, alignment: .center)
                .frame(height: halfHeight, alignment: isTop ? .top : .bottom)
                .clipped()
        }
        .frame(width: cardWidth, height: halfHeight)
    }
}

/// 侧边金属卡槽与中央物理转轴分割线 (Hinge & Split Seam)
struct FlipHingePegsOverlay: View {
    let cardWidth: CGFloat

    var body: some View {
        ZStack {
            // 贯穿整张卡片的极细阴影暗槽缝隙
            Rectangle()
                .fill(Color.black.opacity(0.85))
                .frame(width: cardWidth, height: 1.2)
                .shadow(color: Color.black.opacity(0.6), radius: 1, y: 0.5)

            // 缝隙上缘极细受光高光线
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: cardWidth, height: 0.6)
                Spacer(minLength: 0)
            }
            .frame(height: 1.2)

            // 左右两侧实体机械翻转卡榫转轴
            HStack {
                // 左侧铰链卡榫
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#4A4D58"), Color(hex: "#1E2026")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 4.5, height: 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.4)
                    )
                    .shadow(color: Color.black.opacity(0.5), radius: 1.5, x: 1, y: 0)
                    .offset(x: -2.5)

                Spacer()

                // 右侧铰链卡榫
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#4A4D58"), Color(hex: "#1E2026")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 4.5, height: 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.4)
                    )
                    .shadow(color: Color.black.opacity(0.5), radius: 1.5, x: -1, y: 0)
                    .offset(x: 2.5)
            }
            .frame(width: cardWidth)
        }
        .allowsHitTesting(false)
    }
}

/// 拟真 3D 机械翻转骨架视图 (分阶段渲染 4 层半片：底层上、底层下、下翻折上半片、落平下半片)
struct FlipDigitFrameView: View {
    let previousDigit: String
    let currentDigit: String
    let progress: Double // 0.0 -> 1.0 (重力非线性曲率)
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let cornerRadius: CGFloat
    let fontSize: CGFloat
    var theme: ZenClockTheme = .carbonDark

    private var isAnimating: Bool {
        progress > 0.0 && progress < 1.0
    }

    var body: some View {
        let halfHeight = cardHeight / 2

        ZStack {
            // 1. 底层静止基座 (2 层)
            VStack(spacing: 0) {
                // 底层上半部：始终提前就绪新数字
                FlipFlapHalf(
                    text: currentDigit,
                    isTop: true,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    cornerRadius: cornerRadius,
                    fontSize: fontSize,
                    theme: theme
                )
                .overlay(
                    Color.black.opacity(isAnimating && progress < 0.5 ? (1.0 - progress * 2.0) * 0.65 : 0.0)
                        .clipShape(
                            UnevenRoundedRectangle(
                                topLeadingRadius: cornerRadius,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0,
                                topTrailingRadius: cornerRadius,
                                style: .continuous
                            )
                        )
                )

                // 底层下半部：翻转未完成前保持旧数字
                FlipFlapHalf(
                    text: isAnimating ? previousDigit : currentDigit,
                    isTop: false,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    cornerRadius: cornerRadius,
                    fontSize: fontSize,
                    theme: theme
                )
                .overlay(
                    Color.black.opacity(isAnimating && progress >= 0.5 ? ((progress - 0.5) / 0.5) * 0.72 : 0.0)
                        .clipShape(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 0,
                                bottomLeadingRadius: cornerRadius,
                                bottomTrailingRadius: cornerRadius,
                                topTrailingRadius: 0,
                                style: .continuous
                            )
                        )
                )
            }

            // 2. 动态 3D 翻落叶片
            if isAnimating {
                if progress < 0.5 {
                    // 前半程 (0.0 -> 0.5)：旧数字上半片从 0° 向下翻折至 -90°
                    let localT = progress / 0.5
                    let angle = -localT * 90.0
                    let shade = localT * localT * 0.55

                    VStack(spacing: 0) {
                        FlipFlapHalf(
                            text: previousDigit,
                            isTop: true,
                            cardWidth: cardWidth,
                            cardHeight: cardHeight,
                            cornerRadius: cornerRadius,
                            fontSize: fontSize,
                            theme: theme
                        )
                        .overlay(
                            Color.black.opacity(shade)
                                .clipShape(
                                    UnevenRoundedRectangle(
                                        topLeadingRadius: cornerRadius,
                                        bottomLeadingRadius: 0,
                                        bottomTrailingRadius: 0,
                                        topTrailingRadius: cornerRadius,
                                        style: .continuous
                                    )
                                )
                        )
                        .shadow(color: Color.black.opacity(localT * 0.5), radius: 6, y: 4)
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 1, y: 0, z: 0),
                            anchor: .bottom,
                            perspective: 0.14
                        )

                        Spacer().frame(height: halfHeight)
                    }
                } else {
                    // 后半程 (0.5 -> 1.0)：新数字下半片从 +90° 向下落平至 0°
                    let localT = (progress - 0.5) / 0.5
                    let angle = (1.0 - localT) * 90.0
                    let shade = (1.0 - localT) * 0.45

                    VStack(spacing: 0) {
                        Spacer().frame(height: halfHeight)

                        FlipFlapHalf(
                            text: currentDigit,
                            isTop: false,
                            cardWidth: cardWidth,
                            cardHeight: cardHeight,
                            cornerRadius: cornerRadius,
                            fontSize: fontSize,
                            theme: theme
                        )
                        .overlay(
                            Color.black.opacity(shade)
                                .clipShape(
                                    UnevenRoundedRectangle(
                                        topLeadingRadius: 0,
                                        bottomLeadingRadius: cornerRadius,
                                        bottomTrailingRadius: cornerRadius,
                                        topTrailingRadius: 0,
                                        style: .continuous
                                    )
                                )
                        )
                        .shadow(color: Color.black.opacity((1.0 - localT) * 0.65), radius: 8, y: -4)
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 1, y: 0, z: 0),
                            anchor: .top,
                            perspective: 0.14
                        )
                    }
                }
            }

            // 3. 中央分割暗槽与两侧金属转轴
            FlipHingePegsOverlay(cardWidth: cardWidth)
        }
        .frame(width: cardWidth, height: cardHeight)
        .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 8)
    }
}

/// 基于 TimelineView 120fps 逐帧物理时间驱动的单个数字翻页卡片
struct FlipDigitCardView: View {
    let digit: String
    var cardWidth: CGFloat = 94
    var cardHeight: CGFloat = 152
    var cornerRadius: CGFloat = 12
    var fontSize: CGFloat = 126
    var theme: ZenClockTheme = .carbonDark

    @State private var previousDigit: String = ""
    @State private var currentDigit: String = ""
    @State private var flipStartTime: Date? = nil

    private let flipDuration: TimeInterval = 0.42

    private func physicalGravityCurve(_ t: Double) -> Double {
        let clamped = min(max(t, 0.0), 1.0)
        if clamped < 0.5 {
            return 2.0 * clamped * clamped
        } else {
            let f = -2.0 * clamped + 2.0
            return 1.0 - (f * f) / 2.0
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0, paused: flipStartTime == nil)) { context in
            let rawProgress: Double = {
                guard let start = flipStartTime else { return 1.0 }
                let elapsed = context.date.timeIntervalSince(start)
                return min(max(elapsed / flipDuration, 0.0), 1.0)
            }()

            let curvedProgress = physicalGravityCurve(rawProgress)

            FlipDigitFrameView(
                previousDigit: previousDigit.isEmpty ? digit : previousDigit,
                currentDigit: currentDigit.isEmpty ? digit : currentDigit,
                progress: curvedProgress,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                cornerRadius: cornerRadius,
                fontSize: fontSize,
                theme: theme
            )
            .onChange(of: rawProgress >= 1.0) { _, finished in
                if finished {
                    flipStartTime = nil
                    previousDigit = currentDigit
                }
            }
        }
        .onAppear {
            previousDigit = digit
            currentDigit = digit
            flipStartTime = nil
        }
        .onChange(of: digit) { oldVal, newVal in
            guard oldVal != newVal else { return }
            previousDigit = oldVal
            currentDigit = newVal
            flipStartTime = Date()
        }
    }
}

/// 双位数翻页卡片组（如 "24"、"43"，十位与个位各自独立按需翻转）
struct FlipDigitPairView: View {
    let valueString: String
    var label: String = ""
    var showLabel: Bool = false
    var cardWidth: CGFloat = 94
    var cardHeight: CGFloat = 152
    var theme: ZenClockTheme = .carbonDark

    private var tensDigit: String {
        valueString.count >= 1 ? String(valueString.prefix(1)) : "0"
    }

    private var onesDigit: String {
        valueString.count >= 2 ? String(valueString.suffix(1)) : "0"
    }

    var body: some View {
        VStack(spacing: showLabel ? 12 : 0) {
            HStack(spacing: max(cardWidth * 0.08, 6)) {
                FlipDigitCardView(
                    digit: tensDigit,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    cornerRadius: cardHeight * 0.085,
                    fontSize: cardHeight * 0.83,
                    theme: theme
                )
                FlipDigitCardView(
                    digit: onesDigit,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    cornerRadius: cardHeight * 0.085,
                    fontSize: cardHeight * 0.83,
                    theme: theme
                )
            }

            if showLabel && !label.isEmpty {
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2.5)
                    .foregroundStyle(Color.white.opacity(0.35))
                    .padding(.top, 12)
            }
        }
    }
}

/// 完整的拟真机械翻页时钟面板 (MM : SS)
struct FlipClockTimerView: View {
    let minutesString: String
    let secondsString: String
    var cardWidth: CGFloat = 94
    var cardHeight: CGFloat = 152
    var showLabels: Bool = false
    var theme: ZenClockTheme = .carbonDark
    var isRunning: Bool = true

    @State private var colonOpacity: Double = 1.0

    var body: some View {
        let colonDotSize = max(cardHeight * 0.065, 8)
        let colonSpacing = max(cardHeight * 0.16, 16)
        let pairSpacing = max(cardHeight * 0.14, 18)

        HStack(alignment: .center, spacing: pairSpacing) {
            FlipDigitPairView(
                valueString: minutesString,
                label: "MINUTES",
                showLabel: showLabels,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                theme: theme
            )

            VStack(spacing: colonSpacing) {
                Circle()
                    .fill(theme.textColor.opacity(colonOpacity))
                    .frame(width: colonDotSize, height: colonDotSize)
                    .shadow(color: theme.accentColor.opacity(0.4), radius: colonDotSize * 0.6)

                Circle()
                    .fill(theme.textColor.opacity(colonOpacity))
                    .frame(width: colonDotSize, height: colonDotSize)
                    .shadow(color: theme.accentColor.opacity(0.4), radius: colonDotSize * 0.6)
            }
            .offset(y: showLabels ? -14 : 0)
            .onAppear {
                updateColonBlink(running: isRunning)
            }
            .onChange(of: isRunning) { _, running in
                updateColonBlink(running: running)
            }

            FlipDigitPairView(
                valueString: secondsString,
                label: "SECONDS",
                showLabel: showLabels,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                theme: theme
            )
        }
    }

    private func updateColonBlink(running: Bool) {
        if running {
            colonOpacity = 1.0
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                colonOpacity = 0.35
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                colonOpacity = 0.85
            }
        }
    }
}
