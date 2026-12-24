import SwiftUI

// MARK: - 1. 物理按压回弹按钮样式 (Spring Press)
struct TactilePressButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.965
    var pressedOpacity: Double = 0.92

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.62, blendDuration: 0), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == TactilePressButtonStyle {
    static var tactile: TactilePressButtonStyle {
        TactilePressButtonStyle()
    }

    static func tactile(scale: CGFloat = 0.965, opacity: Double = 0.92) -> TactilePressButtonStyle {
        TactilePressButtonStyle(pressedScale: scale, pressedOpacity: opacity)
    }
}

// MARK: - 2. 弹性过冲开关样式 (Bouncy Switch)
struct EditorialBouncyToggleStyle: ToggleStyle {
    let isDark: Bool
    var accent: Color? = nil
    var expandsLabel: Bool = true

    @Environment(\.appTheme) private var theme
    @State private var isStretching: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: expandsLabel ? AppThemeTokens.Spacing.sm : 6) {
            if expandsLabel {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                configuration.label
            }

            switchPill(isOn: configuration.isOn) {
                isStretching = true
                withAnimation(.spring(response: 0.30, dampingFraction: 0.58)) {
                    configuration.isOn.toggle()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.68)) {
                        isStretching = false
                    }
                }
            }
        }
        .fixedSize(horizontal: !expandsLabel, vertical: true)
    }

    private func switchPill(isOn: Bool, onTap: @escaping () -> Void) -> some View {
        let activeColor = accent ?? theme.accent
        let trackColor = isOn ? activeColor : theme.pillInactive
        let borderColor = isOn ? activeColor.opacity(theme.style == .butterHatch ? 0.9 : 0.35) : (theme.style == .butterHatch ? theme.outline : theme.hairline)
        let knobColor: Color = {
            if isOn && (theme.style == .basaltPeriod || theme.style == .butterHatch) {
                return theme.onAccent
            }
            return theme.style == .butterHatch ? Color(hex: "#FDFCF7") : Color.white
        }()

        return Button(action: onTap) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(trackColor)
                    .capsuleBorder(borderColor, lineWidth: theme.style == .butterHatch ? 1.2 : 1)
                    .animation(.easeOut(duration: 0.22), value: isOn)

                Circle()
                    .fill(knobColor)
                    .frame(width: 16, height: 16)
                    .scaleEffect(x: isStretching ? 1.24 : 1.0, y: isStretching ? 0.92 : 1.0, anchor: isOn ? .trailing : .leading)
                    .shadow(color: theme.shadowColor(isHovered: false), radius: 2, x: 0, y: 1)
                    .padding(3)
            }
            .frame(width: 38, height: 22)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "开启" : "关闭")
    }
}

// MARK: - 3. 鼠标悬停光影跟随修饰符 (Hover Spotlight)
struct HoverSpotlightModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 16
    var tint: Color? = nil

    @Environment(\.appTheme) private var theme
    @State private var hoverPoint: CGPoint? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        if theme.isFlatNoShadowCards || theme.usesPlainListRows || theme.usesGlassPanels {
            content
        } else {
            content
                .overlay {
                    if let point = hoverPoint {
                        GeometryReader { _ in
                            let glowColor = (tint ?? theme.accent)
                                .opacity(isDark ? 0.14 : 0.085)
                            RadialGradient(
                                colors: [glowColor, glowColor.opacity(0.0)],
                                center: .center,
                                startRadius: 2,
                                endRadius: 110
                            )
                            .frame(width: 220, height: 220)
                            .position(point)
                            .allowsHitTesting(false)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
                .onContinuousHover(coordinateSpace: .local) { phase in
                    switch phase {
                    case .active(let location):
                        hoverPoint = location
                    case .ended:
                        hoverPoint = nil
                    }
                }
        }
    }
}

extension View {
    func editorialSpotlight(isDark: Bool, cornerRadius: CGFloat = 16, tint: Color? = nil) -> some View {
        modifier(HoverSpotlightModifier(isDark: isDark, cornerRadius: cornerRadius, tint: tint))
    }
}

// MARK: - 4. 手绘路径描边对勾 (0.3s Path Drawing)
struct AnimatedCheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.25, y: h * 0.52))
        path.addLine(to: CGPoint(x: w * 0.43, y: h * 0.70))
        path.addLine(to: CGPoint(x: w * 0.76, y: h * 0.34))
        return path
    }
}

struct EditorialAnimatedCheckmark: View {
    let isChecked: Bool
    var size: CGFloat = 16
    let isDark: Bool
    var uncheckedColor: Color? = nil

    @Environment(\.appTheme) private var theme
    @State private var drawProgress: CGFloat = 0

    var body: some View {
        let checkedFill: Color = {
            switch theme.style {
            case .butterHatch, .basaltPeriod:
                return theme.accent
            case .native:
                return theme.accent
            case .editorialPaper:
                return theme.positive
            }
        }()
        let checkStroke: Color = {
            switch theme.style {
            case .butterHatch, .basaltPeriod, .native:
                return theme.onAccent
            case .editorialPaper:
                return Color(hex: "#FCFAF7")
            }
        }()
        let outlineColor: Color = {
            if theme.style == .butterHatch || theme.style == .basaltPeriod {
                return theme.inkPrimary
            }
            return uncheckedColor ?? theme.inkMuted
        }()

        ZStack {
            Circle()
                .fill(isChecked ? checkedFill : (theme.style == .butterHatch ? theme.canvas : Color.clear))
                .overlay(
                    Circle()
                        .strokeBorder(
                            isChecked ? checkedFill : outlineColor.opacity(theme.style == .butterHatch ? 0.9 : 0.75),
                            lineWidth: 1.5
                        )
                )

            AnimatedCheckmarkShape()
                .trim(from: 0, to: drawProgress)
                .stroke(
                    checkStroke,
                    style: StrokeStyle(lineWidth: max(size * 0.125, 1.6), lineCap: .round, lineJoin: .round)
                )
        }
        .frame(width: size, height: size)
        .scaleEffect(isChecked ? 1.0 : 0.96)
        .animation(.spring(response: 0.26, dampingFraction: 0.68), value: isChecked)
        .onAppear {
            drawProgress = isChecked ? 1.0 : 0.0
        }
        .onChange(of: isChecked) { _, newValue in
            if newValue {
                drawProgress = 0
                withAnimation(.easeOut(duration: 0.28)) {
                    drawProgress = 1.0
                }
            } else {
                withAnimation(.easeIn(duration: 0.14)) {
                    drawProgress = 0.0
                }
            }
        }
    }
}

// MARK: - 5. 暖纸呼吸扫光骨架屏 (Shimmer Skeleton)
struct EditorialShimmerView: View {
    let isDark: Bool
    var cornerRadius: CGFloat = 6

    @Environment(\.appTheme) private var theme
    @State private var phase: CGFloat = -0.6

    var body: some View {
        let base = theme.pillInactive
        let highlight = isDark
            ? Color.white.opacity(0.14)
            : Color.white.opacity(0.72)

        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(base)
            .overlay {
                GeometryReader { geo in
                    let width = max(geo.size.width, 40)
                    LinearGradient(
                        colors: [.clear, highlight, .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: width * 0.65)
                    .offset(x: phase * width * 1.65)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
            .onAppear {
                phase = -0.6
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1.1
                }
            }
    }
}
