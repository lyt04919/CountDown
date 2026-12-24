import SwiftUI

// MARK: - 全局界面设计风格枚举（保留默认暖纸书卷，新增三套精选风格）
enum AppDesignStyle: String, Codable, CaseIterable, Identifiable {
    case editorialPaper = "editorialPaper"
    case butterHatch = "butterHatch"
    case native = "native"
    case basaltPeriod = "basaltPeriod"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .editorialPaper: return "暖纸书卷"
        case .butterHatch: return "Butter Hatch"
        case .native: return "Native"
        case .basaltPeriod: return "Basalt Period"
        }
    }

    var shortBadge: String {
        switch self {
        case .editorialPaper: return "默认"
        case .butterHatch: return "手账排线"
        case .native: return "原生光感"
        case .basaltPeriod: return "玄武岩"
        }
    }

    var tagline: String {
        switch self {
        case .editorialPaper: return "仿手工暖纸、陶土红点缀与衬线排版"
        case .butterHatch: return "奶油纸本、粗衬线、错位黄油色与波浪线"
        case .native: return "雾蓝琥珀大气、磨砂玻璃面板与极简数字"
        case .basaltPeriod: return "冷灰纸 × 玄武岩黑卡、无影白石与句号标题"
        }
    }
}

// MARK: - 统一设计 Token（所有颜色、材质、圆角、阴影、字体与风格特征的单一事实来源）
struct AppThemeTokens: Equatable {
    let style: AppDesignStyle
    let isDark: Bool

    // MARK: 8pt 间距标尺
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: 固定调色板（海报模板 / 兼容色标）
    enum Palette {
        static let terracotta = Color(hex: "#B85D3B")
        static let terracottaWarm = Color(hex: "#C0613E")
        static let terracottaDark = Color(hex: "#CC6E4B")
        static let sageGreen = Color(hex: "#5C8A6D")
        static let ochreAmber = Color(hex: "#C68B3E")
        static let slateOcean = Color(hex: "#3D6373")
        static let cinnabarRed = Color(hex: "#B94A3E")
        static let cinnabarSoftLight = Color(hex: "#F4E3DF")
        static let mutedPlum = Color(hex: "#7A637A")

        static let editorialHexes: [String] = [
            "#B85D3B", "#3D6373", "#5C8A6D", "#C68B3E",
            "#B94A3E", "#7A637A", "#8B6F56", "#5E646B"
        ]

        // Butter Hatch 六枚复古版画画牌色（内容色，不作 UI 背景）
        static let butterPlateColors: [Color] = [
            Color(hex: "#97A59A"), // sage
            Color(hex: "#D3A48C"), // clay
            Color(hex: "#9DAAB4"), // dusk
            Color(hex: "#B7A0AB"), // plum
            Color(hex: "#E9D08A"), // straw
            Color(hex: "#AEAA82"), // olive
            Color(hex: "#38332C")  // warm black
        ]

        // Basalt Period 粉彩小徽章（唯一色彩来源）
        static let basaltBadges: [Color] = [
            Color(hex: "#B49BE6"), // lavender
            Color(hex: "#E8DAC2"), // sand
            Color(hex: "#BDD0C2"), // sage
            Color(hex: "#CAD6E2")  // mist
        ]
    }

    static let defaultEditorial = AppThemeTokens(style: .editorialPaper, isDark: false)

    // MARK: 风格结构特征开关
    var usesGlassPanels: Bool { style == .native }
    var usesSquiggleIndicator: Bool { style == .butterHatch }
    var usesPicturePlates: Bool { style == .butterHatch }
    var usesHeroSlab: Bool { style == .basaltPeriod }
    var usesPeriodTitles: Bool { style == .basaltPeriod }
    var usesMonochromeIcons: Bool { style == .native }
    var usesNowMarker: Bool { style == .native }
    var usesOutlineTodayBox: Bool { style == .basaltPeriod || style == .butterHatch }
    var usesOffsetSpot: Bool { style == .butterHatch }
    var usesPlainListRows: Bool { style == .butterHatch }
    var usesPastelBadges: Bool { style == .basaltPeriod }
    var usesFlatCalendarSheet: Bool { style == .butterHatch }
    var usesSerifTypography: Bool { style == .editorialPaper || style == .butterHatch }
    var isFlatNoShadowCards: Bool { style == .basaltPeriod }
    var usesWhiteRaisedSegment: Bool { style == .native }
    var usesRoundKeyButtons: Bool { style == .butterHatch || style == .native || style == .basaltPeriod }

    // MARK: 圆角家族
    var cardRadius: CGFloat {
        switch style {
        case .editorialPaper: return 16
        case .butterHatch: return 14
        case .native: return 24
        case .basaltPeriod: return 22
        }
    }

    var heroCardRadius: CGFloat {
        switch style {
        case .editorialPaper: return 18
        case .butterHatch: return 18
        case .native: return 26
        case .basaltPeriod: return 28
        }
    }

    var compactCardRadius: CGFloat {
        switch style {
        case .editorialPaper: return 12
        case .butterHatch: return 12
        case .native: return 20
        case .basaltPeriod: return 18
        }
    }

    var dayCellRadius: CGFloat {
        switch style {
        case .editorialPaper: return 13
        case .butterHatch: return 8
        case .native: return 14
        case .basaltPeriod: return 16
        }
    }

    var iconBoxRadius: CGFloat {
        switch style {
        case .editorialPaper: return 12
        case .butterHatch: return 6
        case .native: return 10
        case .basaltPeriod: return 14
        }
    }

    var inputRadius: CGFloat {
        switch style {
        case .editorialPaper: return 11
        case .butterHatch: return 10
        case .native: return 18
        case .basaltPeriod: return 16
        }
    }

    var sheetRadius: CGFloat {
        switch style {
        case .editorialPaper: return 18
        case .butterHatch: return 20
        case .native: return 28
        case .basaltPeriod: return 28
        }
    }

    // MARK: 核心主色与语义色
    var accent: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Palette.terracottaDark : Palette.terracotta
        case .butterHatch:
            return isDark ? Color(hex: "#EFE8D6") : Color(hex: "#222322")
        case .native:
            return isDark ? Color(hex: "#E9B45C") : Color(hex: "#B4791F")
        case .basaltPeriod:
            return isDark ? Color(hex: "#F2F3F3") : Color(hex: "#1C1D1E")
        }
    }

    /// 选中底衬 / 徽章浅底
    var accentSoft: Color {
        switch style {
        case .editorialPaper:
            return accent.opacity(isDark ? 0.22 : 0.12)
        case .butterHatch:
            return isDark ? Color(hex: "#F8E098").opacity(0.20) : Color(hex: "#F8E098").opacity(0.55)
        case .native:
            return isDark ? Color(hex: "#E9B45C").opacity(0.22) : Color(hex: "#F2C97A").opacity(0.28)
        case .basaltPeriod:
            return isDark ? Color(hex: "#27292B") : Color(hex: "#EDEEEE")
        }
    }

    /// 主按钮 / 激活胶囊的文字与图标色（确保高对比度）
    var onAccent: Color {
        switch style {
        case .editorialPaper:
            return .white
        case .butterHatch:
            return isDark ? Color(hex: "#1E1C19") : Color(hex: "#F0EAD8")
        case .native:
            return isDark ? Color(hex: "#111113") : .white
        case .basaltPeriod:
            return isDark ? Color(hex: "#161718") : .white
        }
    }

    /// 主行动按钮背景（Native 使用浅暖金 Glow #F2C97A 配黑字）
    var primaryButtonFill: Color {
        switch style {
        case .native:
            return isDark ? Color(hex: "#F3CB84") : Color(hex: "#F2C97A")
        default:
            return accent
        }
    }

    var onPrimaryButton: Color {
        switch style {
        case .native:
            return Color(hex: "#111113")
        default:
            return onAccent
        }
    }

    /// Native 发光暖色 / Butter Hatch 错位黄油色
    var spotColor: Color {
        switch style {
        case .editorialPaper: return Palette.ochreAmber
        case .butterHatch: return Color(hex: "#F8E098")
        case .native: return isDark ? Color(hex: "#F3CB84") : Color(hex: "#F2C97A")
        case .basaltPeriod: return isDark ? Color(hex: "#36383A") : Color(hex: "#D6D8D8")
        }
    }

    /// 正向 / 实时信号色
    var positive: Color {
        switch style {
        case .editorialPaper: return Palette.sageGreen
        case .butterHatch: return Color(hex: "#218871")
        case .native: return isDark ? Color(hex: "#6AA882") : Color(hex: "#3F7D58")
        case .basaltPeriod: return isDark ? Color(hex: "#F2F3F3") : Color(hex: "#1C1D1E")
        }
    }

    var positiveSoft: Color {
        positive.opacity(isDark ? 0.22 : 0.14)
    }

    var warning: Color {
        switch style {
        case .editorialPaper: return Palette.ochreAmber
        case .butterHatch: return isDark ? Color(hex: "#F8E098") : Color(hex: "#222322")
        case .native: return isDark ? Color(hex: "#E9B45C") : Color(hex: "#B4791F")
        case .basaltPeriod: return isDark ? Color(hex: "#D3D5D6") : Color(hex: "#3A3C3E")
        }
    }

    var destructive: Color {
        switch style {
        case .editorialPaper: return Palette.cinnabarRed
        case .butterHatch: return Color(hex: "#B4533C")
        case .native: return isDark ? Color(hex: "#E06A52") : Color(hex: "#C2452D")
        case .basaltPeriod: return isDark ? Color(hex: "#F2F3F3") : Color(hex: "#161718")
        }
    }

    var destructiveSoft: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Palette.cinnabarRed.opacity(0.24) : Palette.cinnabarSoftLight
        case .butterHatch:
            return Color(hex: "#B4533C").opacity(isDark ? 0.24 : 0.12)
        case .native:
            return destructive.opacity(isDark ? 0.20 : 0.12)
        case .basaltPeriod:
            return isDark ? Color(hex: "#27292B") : Color(hex: "#EDEEEE")
        }
    }

    var onPositive: Color {
        switch style {
        case .editorialPaper: return .white
        case .butterHatch: return Color(hex: "#F7F5EC")
        case .native: return isDark ? Color(hex: "#111113") : .white
        case .basaltPeriod: return isDark ? Color(hex: "#161718") : .white
        }
    }

    var onDestructive: Color {
        switch style {
        case .editorialPaper: return .white
        case .butterHatch: return Color(hex: "#F7F5EC")
        case .native: return .white
        case .basaltPeriod: return isDark ? Color(hex: "#161718") : .white
        }
    }

    /// 节假日/周末强调色
    var holidayColor: Color {
        switch style {
        case .editorialPaper: return Palette.cinnabarRed
        case .butterHatch: return Color(hex: "#B4533C")
        case .native: return isDark ? Color(hex: "#E9B45C") : Color(hex: "#B4791F")
        case .basaltPeriod: return isDark ? Color(hex: "#F2F3F3") : Color(hex: "#161718")
        }
    }

    var holidaySoft: Color {
        switch style {
        case .editorialPaper: return destructiveSoft
        case .butterHatch: return Color(hex: "#B4533C").opacity(isDark ? 0.24 : 0.12)
        case .native: return accentSoft
        case .basaltPeriod: return isDark ? Color(hex: "#27292B") : Color(hex: "#EDEEEE")
        }
    }

    var mutedPlum: Color {
        switch style {
        case .editorialPaper: return Palette.mutedPlum
        case .butterHatch: return Color(hex: "#B7A0AB")
        case .native: return inkSecondary
        case .basaltPeriod: return Color(hex: "#B49BE6")
        }
    }

    var ochreAmber: Color {
        switch style {
        case .editorialPaper: return Palette.ochreAmber
        case .butterHatch: return Color(hex: "#C7A44E")
        case .native: return accent
        case .basaltPeriod: return inkPrimary
        }
    }

    // MARK: 画布与表面色
    var canvas: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#191715") : Color(hex: "#F6F1EA")
        case .butterHatch:
            return isDark ? Color(hex: "#1E1C19") : Color(hex: "#F0EAD8")
        case .native:
            return isDark ? Color(hex: "#0B0B0D") : Color(hex: "#F6F6F4")
        case .basaltPeriod:
            return isDark ? Color(hex: "#111213") : Color(hex: "#EEEFEF")
        }
    }

    var canvasGradientColors: [Color] {
        switch style {
        case .editorialPaper:
            return isDark
                ? [Color(hex: "#1B1815"), Color(hex: "#161412")]
                : [Color(hex: "#F7F3EE"), Color(hex: "#F2EBE0")]
        case .butterHatch:
            return [canvas, canvas]
        case .native:
            return isDark
                ? [Color(hex: "#141A20"), Color(hex: "#0B0B0D")]
                : [Color(hex: "#DCE5EB"), Color(hex: "#F6F6F4")]
        case .basaltPeriod:
            return [canvas, canvas]
        }
    }

    var nativeMistColor: Color {
        isDark ? Color(hex: "#141A20") : Color(hex: "#DCE5EB")
    }

    var nativeGlowColor: Color {
        isDark ? Color(hex: "#F3CB84") : Color(hex: "#F2C97A")
    }

    /// 次级大平面（Butter Hatch 日历 Sheet `#F7F5EC`）
    var sheetSurface: Color {
        switch style {
        case .butterHatch:
            return isDark ? Color(hex: "#262320") : Color(hex: "#F7F5EC")
        default:
            return surface(isHovered: false)
        }
    }

    func surface(isHovered: Bool = false) -> Color {
        switch style {
        case .editorialPaper:
            if isDark {
                return isHovered ? Color(hex: "#2D2823").opacity(0.90) : Color(hex: "#23201C").opacity(0.78)
            }
            return isHovered ? Color(hex: "#FFFDFA") : Color(hex: "#FCFAF7")
        case .butterHatch:
            if isDark {
                return isHovered ? Color(hex: "#35302B") : Color(hex: "#2E2A26")
            }
            return isHovered ? Color(hex: "#FFFEF9") : Color(hex: "#FDFCF7")
        case .native:
            if isDark {
                return Color(hex: "#28282D").opacity(isHovered ? 0.84 : 0.74)
            }
            return Color.white.opacity(isHovered ? 0.88 : 0.78)
        case .basaltPeriod:
            if isDark {
                return isHovered ? Color(hex: "#242629") : Color(hex: "#1C1D1F")
            }
            return isHovered ? Color(hex: "#FAFAFB") : Color.white
        }
    }

    var surfaceElevated: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#2B2621").opacity(0.92) : Color(hex: "#FCFAF7")
        case .butterHatch:
            return isDark ? Color(hex: "#332F2A") : Color(hex: "#FDFCF7")
        case .native:
            return isDark ? Color(hex: "#2C2C30").opacity(0.84) : Color.white.opacity(0.88)
        case .basaltPeriod:
            return isDark ? Color(hex: "#222427") : Color.white
        }
    }

    var pillInactive: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#2E2924").opacity(0.85) : Color(hex: "#EAE3D6")
        case .butterHatch:
            return isDark ? Color(hex: "#322E29") : Color(hex: "#E6DFC9")
        case .native:
            return isDark ? Color(hex: "#2A2A2E") : Color(hex: "#ECECE9")
        case .basaltPeriod:
            return isDark ? Color(hex: "#27292B") : Color(hex: "#EDEEEE")
        }
    }

    var weekendBand: Color {
        switch style {
        case .editorialPaper:
            return pillInactive.opacity(isDark ? 0.30 : 0.42)
        case .butterHatch:
            return isDark ? Color(hex: "#2B2722").opacity(0.55) : Color(hex: "#EAE3CE").opacity(0.65)
        case .native:
            return isDark ? Color.white.opacity(0.03) : Color(hex: "#ECECE9").opacity(0.45)
        case .basaltPeriod:
            return isDark ? Color(hex: "#191A1C") : Color(hex: "#E5E6E7").opacity(0.68)
        }
    }

    var hairline: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#453D35").opacity(0.78) : Color(hex: "#E6DFD5")
        case .butterHatch:
            return isDark ? Color(hex: "#443E35") : Color(hex: "#D9D2BD")
        case .native:
            return isDark ? Color(hex: "#303034") : Color(hex: "#DCDCD8")
        case .basaltPeriod:
            return isDark ? Color(hex: "#2A2C2E") : Color(hex: "#E2E3E3")
        }
    }

    var outline: Color {
        switch style {
        case .editorialPaper:
            return hairline
        case .butterHatch:
            return isDark ? Color(hex: "#EFE8D6").opacity(0.78) : Color(hex: "#222322")
        case .native:
            return isDark ? Color.white.opacity(0.18) : Color.white.opacity(0.85)
        case .basaltPeriod:
            return isDark ? Color(hex: "#36383A") : Color(hex: "#D6D8D8")
        }
    }

    var divider: Color { hairline }

    var scrim: Color {
        switch style {
        case .editorialPaper:
            return Color(hex: "#12100E").opacity(isDark ? 0.56 : 0.24)
        case .butterHatch:
            return Color(hex: "#1E1C19").opacity(isDark ? 0.58 : 0.22)
        case .native:
            return Color.black.opacity(isDark ? 0.52 : 0.18)
        case .basaltPeriod:
            return Color(hex: "#0D0E0F").opacity(isDark ? 0.62 : 0.22)
        }
    }

    // MARK: 文本色阶
    var inkPrimary: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#F3EDE4") : Color(hex: "#1E1F22")
        case .butterHatch:
            return isDark ? Color(hex: "#EFE8D6") : Color(hex: "#222322")
        case .native:
            return isDark ? Color(hex: "#F5F5F7") : Color(hex: "#111113")
        case .basaltPeriod:
            return isDark ? Color(hex: "#F2F3F3") : Color(hex: "#161718")
        }
    }

    var inkSecondary: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#A89F95") : Color(hex: "#767471")
        case .butterHatch:
            return isDark ? Color(hex: "#A69F8E") : Color(hex: "#696457")
        case .native:
            return isDark ? Color(hex: "#98989F") : Color(hex: "#6E6E73")
        case .basaltPeriod:
            return isDark ? Color(hex: "#8F9294") : Color(hex: "#7C7F81")
        }
    }

    var inkMuted: Color {
        switch style {
        case .editorialPaper:
            return isDark ? Color(hex: "#7C746B") : Color(hex: "#8C8882")
        case .butterHatch:
            return isDark ? Color(hex: "#736D60") : Color(hex: "#ABA38C")
        case .native:
            return isDark ? Color(hex: "#4A4A50") : Color(hex: "#B4B4B9")
        case .basaltPeriod:
            return isDark ? Color(hex: "#5E6163") : Color(hex: "#B4B7B8")
        }
    }

    // MARK: Basalt 玄武岩焦点大卡渐变
    var heroSlabGradient: [Color] {
        isDark
            ? [Color(hex: "#000000"), Color(hex: "#0B0C0D"), Color(hex: "#2A2B2C")]
            : [Color(hex: "#030303"), Color(hex: "#161718"), Color(hex: "#3A3B3C")]
    }

    var heroSlabButtonFill: Color { Color(hex: "#F6F6F6") }
    var heroSlabButtonInk: Color { Color(hex: "#161718") }

    // MARK: 阴影参数
    func shadowColor(isHovered: Bool = false) -> Color {
        switch style {
        case .editorialPaper:
            if isDark { return Color.black.opacity(isHovered ? 0.36 : 0.24) }
            let base = Color(red: 139.0 / 255.0, green: 115.0 / 255.0, blue: 85.0 / 255.0)
            return base.opacity(isHovered ? 0.14 : 0.08)
        case .butterHatch:
            let base = Color(hex: "#38332C")
            if isDark { return Color.black.opacity(isHovered ? 0.42 : 0.30) }
            return base.opacity(isHovered ? 0.20 : 0.14)
        case .native:
            if isDark { return .clear }
            return Color(hex: "#111113").opacity(isHovered ? 0.10 : 0.065)
        case .basaltPeriod:
            return .clear
        }
    }

    func shadowRadius(isHovered: Bool = false) -> CGFloat {
        switch style {
        case .editorialPaper: return isHovered ? 10 : 6
        case .butterHatch: return isHovered ? 12 : 8
        case .native: return isHovered ? 16 : 12
        case .basaltPeriod: return 0
        }
    }

    func shadowY(isHovered: Bool = false) -> CGFloat {
        switch style {
        case .editorialPaper: return isHovered ? 4 : 2
        case .butterHatch: return isHovered ? 6 : 4
        case .native: return isHovered ? 8 : 6
        case .basaltPeriod: return 0
        }
    }

    // MARK: 卡片边框
    func cardBorderColor(override: Color? = nil) -> Color {
        if let override { return override }
        switch style {
        case .editorialPaper:
            return hairline
        case .butterHatch:
            return isDark ? Color(hex: "#EFE8D6").opacity(0.14) : Color(hex: "#222322").opacity(0.08)
        case .native:
            return isDark ? Color.white.opacity(0.18) : Color.white.opacity(0.90)
        case .basaltPeriod:
            return hairline
        }
    }

    var cardBorderWidth: CGFloat {
        switch style {
        case .editorialPaper: return 1.0
        case .butterHatch: return 0.75
        case .native: return 0.65
        case .basaltPeriod: return 1.0
        }
    }

    // MARK: 内容色彩适配（让各风格卡片与圆点自然协调）
    func eventDisplayColor(rawColor: Color, index: Int = 0) -> Color {
        switch style {
        case .editorialPaper:
            return rawColor
        case .butterHatch:
            return Palette.butterPlateColors[abs(index) % Palette.butterPlateColors.count]
        case .native:
            return accent
        case .basaltPeriod:
            return Palette.basaltBadges[abs(index) % Palette.basaltBadges.count]
        }
    }

    func butterPlateColor(for key: String) -> Color {
        let hash = key.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return Palette.butterPlateColors[abs(hash) % Palette.butterPlateColors.count]
    }

    func basaltBadgeColor(for key: String) -> Color {
        let hash = key.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return Palette.basaltBadges[abs(hash) % Palette.basaltBadges.count]
    }

    func formattedDisplayTitle(_ raw: String) -> String {
        guard usesPeriodTitles else { return raw }
        if raw.hasSuffix(".") || raw.hasSuffix("。") { return raw }
        return "\(raw)."
    }

    // MARK: 字体工厂
    func titleFont(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        switch style {
        case .editorialPaper:
            return .system(size: size, weight: weight, design: .serif)
        case .butterHatch:
            return .system(size: size, weight: .bold, design: .serif)
        case .native:
            return .system(size: size, weight: weight == .bold ? .semibold : weight, design: .default)
        case .basaltPeriod:
            return .system(size: size, weight: .bold, design: .default)
        }
    }

    func numberFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        switch style {
        case .editorialPaper:
            return .system(size: size, weight: weight, design: .serif).monospacedDigit()
        case .butterHatch:
            if NSFont(name: "Georgia-Bold", size: size) != nil {
                return Font.custom("Georgia-Bold", size: size).monospacedDigit()
            }
            return .system(size: size, weight: .bold, design: .serif).monospacedDigit()
        case .native:
            return .system(size: size, weight: .medium, design: .default).monospacedDigit()
        case .basaltPeriod:
            return .system(size: size, weight: weight, design: .default).monospacedDigit()
        }
    }

    func asideFont(size: CGFloat = 12) -> Font {
        switch style {
        case .butterHatch:
            return .system(size: size, weight: .regular, design: .serif)
        default:
            return .system(size: size, weight: .regular, design: .default)
        }
    }

    func titleTracking(for size: CGFloat) -> CGFloat {
        switch style {
        case .editorialPaper: return -size * 0.02
        case .butterHatch: return -size * 0.018
        case .native: return -size * 0.02
        case .basaltPeriod: return -size * 0.03
        }
    }

    func eyebrowFont(size: CGFloat = 9.5, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    func bodyFont(size: CGFloat = 12.5, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    func monoFont(size: CGFloat = 11.5, weight: Font.Weight = .medium) -> Font {
        switch style {
        case .native:
            return .system(size: size, weight: weight, design: .default).monospacedDigit()
        default:
            return .system(size: size, weight: weight, design: .monospaced)
        }
    }

    // MARK: 眉标视图
    @ViewBuilder
    func eyebrowView(left: String = "COUNTDOWN", right: String = "ONE", size: CGFloat = 9) -> some View {
        switch style {
        case .editorialPaper:
            HStack(spacing: 5) {
                Text(left)
                Text("/").foregroundStyle(accent)
                Text(right)
            }
            .font(eyebrowFont(size: size, weight: .semibold))
            .tracking(2.2)
            .textCase(.uppercase)
            .foregroundStyle(inkSecondary)
        case .butterHatch:
            HStack(spacing: 5) {
                Circle()
                    .fill(positive)
                    .frame(width: 5, height: 5)
                Text("\(left) · \(right)")
                    .font(eyebrowFont(size: size, weight: .semibold))
                    .tracking(1.6)
                    .textCase(.uppercase)
                    .foregroundStyle(inkSecondary)
            }
        case .native:
            Text("\(left.capitalized) · \(right.capitalized)")
                .font(eyebrowFont(size: size + 1, weight: .semibold))
                .foregroundStyle(inkSecondary)
        case .basaltPeriod:
            Text("\(left) \(right)")
                .font(eyebrowFont(size: size, weight: .semibold))
                .tracking(2.8)
                .textCase(.uppercase)
                .foregroundStyle(inkSecondary)
        }
    }
}

// MARK: - SwiftUI Environment 注入键
private struct AppThemeTokensKey: EnvironmentKey {
    static let defaultValue: AppThemeTokens = .defaultEditorial
}

extension EnvironmentValues {
    var appTheme: AppThemeTokens {
        get { self[AppThemeTokensKey.self] }
        set { self[AppThemeTokensKey.self] = newValue }
    }
}

// MARK: - 统一窗口与弹窗尺寸约束（单一事实来源，防止紧凑/小窗口裁切）
enum ModalLayoutSpec {
    static let compactWindowSize = CGSize(width: 720, height: 485)
    static let desktopMinWindowSize = CGSize(width: 960, height: 620)
    static let desktopIdealWindowSize = CGSize(width: 1040, height: 650)

    enum Kind: CaseIterable {
        case settings
        case poster
        case todoEdit
        case scheduleEdit
        case countdownEdit
    }

    struct ClampedBounds: Equatable {
        let width: CGFloat
        let height: CGFloat?
        let maxHeight: CGFloat
    }

    static func safeInset(isCompact: Bool) -> CGFloat {
        isCompact ? 16 : 24
    }

    static func clampedFrame(for kind: Kind, in container: CGSize, isCompact: Bool) -> ClampedBounds {
        let inset = safeInset(isCompact: isCompact)
        let availW = max(240, container.width - inset * 2)
        let availH = max(240, container.height - inset * 2)

        let prefW: CGFloat
        let prefH: CGFloat?
        let prefMaxH: CGFloat

        switch kind {
        case .settings:
            prefW = 560
            prefH = 600
            prefMaxH = 600
        case .poster:
            prefW = 446
            prefH = 446
            prefMaxH = 446
        case .todoEdit:
            prefW = isCompact ? 344 : 360
            prefH = nil
            prefMaxH = isCompact ? 453 : 560
        case .scheduleEdit:
            prefW = isCompact ? 340 : 380
            prefH = nil
            prefMaxH = isCompact ? 453 : 550
        case .countdownEdit:
            prefW = isCompact ? 344 : 380
            prefH = isCompact ? 450 : 580
            prefMaxH = isCompact ? 450 : 580
        }

        return ClampedBounds(
            width: min(prefW, availW),
            height: prefH.map { min($0, availH) },
            maxHeight: min(prefMaxH, availH)
        )
    }
}

extension View {
    func capsuleBorder(_ color: Color, lineWidth: CGFloat = 1) -> some View {
        overlay(
            Capsule(style: .circular)
                .inset(by: lineWidth / 2)
                .stroke(color, lineWidth: lineWidth)
        )
    }
}

// MARK: - 1. 全局风格背景画布（含 Native 冷雾+琥珀日晕、Butter Hatch 奶油纸、Basalt 冷雾灰）
struct StyleAwareCanvasBackdrop: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        ZStack {
            switch theme.style {
            case .editorialPaper:
                LinearGradient(
                    colors: theme.canvasGradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

            case .butterHatch:
                theme.canvas

            case .native:
                ZStack(alignment: .topTrailing) {
                    theme.canvas

                    // 顶部冷雾垂直大气层
                    LinearGradient(
                        stops: [
                            .init(color: theme.nativeMistColor.opacity(theme.isDark ? 0.95 : 0.92), location: 0.0),
                            .init(color: theme.canvas.opacity(0.0), location: 0.62)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // 右上角柔和琥珀日晕（局部，绝不铺黄整屏）
                    GeometryReader { geo in
                        RadialGradient(
                            stops: [
                                .init(color: theme.nativeGlowColor.opacity(theme.isDark ? 0.18 : 0.36), location: 0.0),
                                .init(color: theme.nativeGlowColor.opacity(theme.isDark ? 0.06 : 0.12), location: 0.42),
                                .init(color: .clear, location: 1.0)
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: max(geo.size.width * 0.42, 240)
                        )
                        .frame(width: max(geo.size.width * 0.85, 480), height: max(geo.size.width * 0.72, 420))
                        .position(x: geo.size.width * 0.88, y: geo.size.height * 0.12)
                    }
                    .allowsHitTesting(false)
                }
                .drawingGroup()

            case .basaltPeriod:
                theme.canvas
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - 2. 风格自适应卡片修饰符
struct ThemedCardModifier: ViewModifier {
    @Environment(\.appTheme) private var theme
    var cornerRadius: CGFloat? = nil
    var isHovered: Bool = false
    var borderColor: Color? = nil
    var borderWidth: CGFloat? = nil

    func body(content: Content) -> some View {
        let radius = cornerRadius ?? theme.cardRadius
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        content
            .background {
                shape
                    .fill(theme.surface(isHovered: isHovered))
                    .shadow(
                        color: theme.shadowColor(isHovered: isHovered),
                        radius: theme.shadowRadius(isHovered: isHovered),
                        x: 0,
                        y: theme.shadowY(isHovered: isHovered)
                    )
                    .overlay {
                        if theme.usesGlassPanels {
                            shape.fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(theme.isDark ? 0.06 : 0.28), location: 0.0),
                                        .init(color: .clear, location: 0.45)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                    }
            }
            .overlay {
                if theme.usesGlassPanels && borderColor == nil {
                    // Native：0.5pt 上亮下淡的白色高光顶边 rim
                    shape.strokeBorder(
                        LinearGradient(
                            colors: theme.isDark
                                ? [Color.white.opacity(0.20), Color.white.opacity(0.04)]
                                : [Color.white.opacity(0.95), Color.white.opacity(0.25)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: borderWidth ?? 0.65
                    )
                } else {
                    shape.strokeBorder(
                        borderColor ?? theme.cardBorderColor(),
                        lineWidth: borderWidth ?? theme.cardBorderWidth
                    )
                }
            }
    }
}

extension View {
    func themedCard(
        cornerRadius: CGFloat? = nil,
        isHovered: Bool = false,
        borderColor: Color? = nil,
        borderWidth: CGFloat? = nil
    ) -> some View {
        modifier(ThemedCardModifier(
            cornerRadius: cornerRadius,
            isHovered: isHovered,
            borderColor: borderColor,
            borderWidth: borderWidth
        ))
    }
}

// MARK: - 3. Butter Hatch 专属装饰：手绘正弦波浪线
struct SquiggleLine: Shape {
    var amplitude: CGFloat = 1.8
    var wavelength: CGFloat = 9.0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 1 else { return path }
        let midY = rect.midY
        path.move(to: CGPoint(x: 0, y: midY))
        let step: CGFloat = 1.0
        var x: CGFloat = 0
        while x <= rect.width {
            let phase = (x / max(wavelength, 2.0)) * 2.0 * .pi
            let y = midY + sin(phase) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
            x += step
        }
        return path
    }
}

// MARK: - 4. Butter Hatch 专属装饰：燕尾书签旗（右上悬挂）
struct BookmarkRibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h))
        path.addLine(to: CGPoint(x: w * 0.5, y: h * 0.72))
        path.addLine(to: CGPoint(x: 0, y: h))
        path.closeSubpath()
        return path
    }
}

struct BookmarkRibbonBadge: View {
    let isDark: Bool

    var body: some View {
        ZStack {
            // 错位黄油色印染底
            BookmarkRibbonShape()
                .fill(Color(hex: "#F8E098"))
                .offset(x: 2, y: 1.5)

            // 炭墨描边
            BookmarkRibbonShape()
                .stroke(
                    isDark ? Color(hex: "#EFE8D6") : Color(hex: "#222322"),
                    style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                )
        }
        .frame(width: 14, height: 24)
    }
}

// MARK: - 5. Butter Hatch 专属装饰：斜线排线纹理
struct HatchPatternOverlay: View {
    var color: Color = Color(hex: "#222322").opacity(0.18)
    var spacing: CGFloat = 4.5
    var lineWidth: CGFloat = 0.85

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                var path = Path()
                let span = size.width + size.height
                var x: CGFloat = -size.height
                while x < span {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x - size.height * 0.65, y: size.height))
                    x += spacing
                }
                context.stroke(path, with: .color(color), lineWidth: lineWidth)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 6. Butter Hatch 专属组件：3:4 复古版画小画牌
struct ButterPicturePlate: View {
    let iconName: String
    let plateColor: Color
    let isDark: Bool
    var width: CGFloat = 34
    var height: CGFloat = 44
    var isTilted: Bool = false

    private var isDarkPlate: Bool {
        plateColor == Color(hex: "#38332C")
    }

    var body: some View {
        let corner: CGFloat = width >= 44 ? 7 : 5.5
        let glyphColor = isDarkPlate ? Color(hex: "#F8E098") : Color(hex: "#222322")

        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(plateColor)

            // 细微斜线排线质感
            HatchPatternOverlay(
                color: isDarkPlate ? Color(hex: "#F8E098").opacity(0.10) : Color(hex: "#222322").opacity(0.08),
                spacing: 4.5,
                lineWidth: 0.7
            )
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))

            // 装订竖向压痕线
            HStack {
                Rectangle()
                    .fill(glyphColor.opacity(0.22))
                    .frame(width: 0.8)
                    .padding(.leading, 4)
                Spacer()
            }

            // 居中圆片与钢笔线条图标
            Circle()
                .fill(isDarkPlate ? Color(hex: "#554E43") : Color(hex: "#F7F5EC"))
                .frame(width: width * 0.62, height: width * 0.62)
                .offset(x: 1)

            Image(systemName: iconName)
                .font(.system(size: max(width * 0.34, 11), weight: .semibold))
                .foregroundStyle(glyphColor)
                .offset(x: 1)
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(
                    isDark ? Color(hex: "#EFE8D6").opacity(0.22) : Color(hex: "#222322").opacity(0.18),
                    lineWidth: 0.8
                )
        )
        .shadow(
            color: Color(hex: "#38332C").opacity(isDark ? 0.30 : 0.16),
            radius: isTilted ? 5 : 2.5,
            x: 0,
            y: isTilted ? 3 : 1.5
        )
        .rotationEffect(.degrees(isTilted ? -3 : 0))
    }
}

// MARK: - 7. Native 专属装饰：进度条末端发光当前点 (Now Marker)
struct NowMarkerDot: View {
    let color: Color
    let glowColor: Color
    var size: CGFloat = 7

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [glowColor.opacity(0.65), glowColor.opacity(0.0)],
                        center: .center,
                        startRadius: size * 0.25,
                        endRadius: size * 1.35
                    )
                )
                .frame(width: size * 2.7, height: size * 2.7)

            Circle()
                .fill(Color.white)
                .frame(width: size + 3, height: size + 3)

            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
    }
}

// MARK: - 8. Basalt Period 专属装饰：抽象几何双色调拱门徽标（无瞳孔构图，内嵌对应事件图标）
struct BasaltSlabEmblem: View {
    var iconName: String = "sparkles"
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            // 深灰衬底竖拱门
            RoundedRectangle(cornerRadius: size * 0.44, style: .continuous)
                .fill(Color(hex: "#46484A"))
                .frame(width: size * 0.80, height: size)

            // 白色错位折纸小圆拱
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.60, height: size * 0.60)
                .offset(x: -size * 0.14, y: size * 0.08)

            // 内嵌玄武岩色事件符号
            Image(systemName: iconName)
                .font(.system(size: max(size * 0.28, 12), weight: .semibold))
                .foregroundStyle(Color(hex: "#161718"))
                .offset(x: -size * 0.14, y: size * 0.08)
        }
        .frame(width: size, height: size)
    }
}
