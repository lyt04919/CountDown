import SwiftUI

// MARK: - 沉浸专注时钟配色皮肤主题库
enum ZenClockTheme: String, Codable, CaseIterable, Identifiable {
    case carbonDark = "深空碳墨"      // 哑光黑炭 + 皓白立体字（默认经典）
    case retroIvory = "复古米白"      // 博朗 Braun 经典台钟米白外壳 + 炭黑高反差
    case hermesOrange = "爱马仕暖橙"  // 典雅暖阳橙高饱和渐变 + 纯黑反差底板
    case cyberNeon = "赛博霓虹"       // 赛博电光青蓝 + 荧光紫双色弥散
    case steelGray = "冷灰金属"       // 工业冷灰不锈钢哑光金属质感

    var id: String { rawValue }

    var topCardGradient: [Color] {
        switch self {
        case .carbonDark:
            return [Color(hex: "#252834"), Color(hex: "#1D202A")]
        case .retroIvory:
            return [Color(hex: "#F5F2EB"), Color(hex: "#E8E3D8")]
        case .hermesOrange:
            return [Color(hex: "#2B2421"), Color(hex: "#211A18")]
        case .cyberNeon:
            return [Color(hex: "#13212B"), Color(hex: "#0F1A24")]
        case .steelGray:
            return [Color(hex: "#32363E"), Color(hex: "#282B32")]
        }
    }

    var bottomCardGradient: [Color] {
        switch self {
        case .carbonDark:
            return [Color(hex: "#191B24"), Color(hex: "#14161E")]
        case .retroIvory:
            return [Color(hex: "#DFD9CD"), Color(hex: "#D4CCC0")]
        case .hermesOrange:
            return [Color(hex: "#1A1513"), Color(hex: "#120E0D")]
        case .cyberNeon:
            return [Color(hex: "#0B141B"), Color(hex: "#070E14")]
        case .steelGray:
            return [Color(hex: "#22252B"), Color(hex: "#1A1C21")]
        }
    }

    var textColor: Color {
        switch self {
        case .carbonDark: return Color(hex: "#F4F6FA")
        case .retroIvory: return Color(hex: "#1E2024")
        case .hermesOrange: return Color(hex: "#FFA270")
        case .cyberNeon: return Color(hex: "#38BDF8")
        case .steelGray: return Color(hex: "#E2E8F0")
        }
    }

    var borderColor: Color {
        switch self {
        case .carbonDark: return Color.white.opacity(0.08)
        case .retroIvory: return Color.black.opacity(0.12)
        case .hermesOrange: return Color(hex: "#F9572A").opacity(0.3)
        case .cyberNeon: return Color(hex: "#38BDF8").opacity(0.35)
        case .steelGray: return Color.white.opacity(0.14)
        }
    }

    var accentColor: Color {
        switch self {
        case .carbonDark: return Color(hex: "#F9572A")
        case .retroIvory: return Color(hex: "#D97706")
        case .hermesOrange: return Color(hex: "#F9572A")
        case .cyberNeon: return Color(hex: "#06B6D4")
        case .steelGray: return Color(hex: "#94A3B8")
        }
    }

    var backgroundGradient: [Color] {
        switch self {
        case .carbonDark:
            return [Color(hex: "#14161F").opacity(0.55), Color.clear]
        case .retroIvory:
            return [Color(hex: "#282522").opacity(0.4), Color.clear]
        case .hermesOrange:
            return [Color(hex: "#F9572A").opacity(0.18), Color.clear]
        case .cyberNeon:
            return [Color(hex: "#0E7490").opacity(0.28), Color(hex: "#7C3AED").opacity(0.15)]
        case .steelGray:
            return [Color(hex: "#334155").opacity(0.35), Color.clear]
        }
    }
}
