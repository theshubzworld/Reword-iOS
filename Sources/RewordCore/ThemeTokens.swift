import SwiftUI

public enum RewordThemeID: String, CaseIterable, Codable, Identifiable, Sendable {
    case auto
    case graphite
    case ceramic
    case paper
    case oled

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: "Auto (System)"
        case .graphite: "Graphite Glass"
        case .ceramic: "Ceramic Frost"
        case .paper: "Warm Paper"
        case .oled: "OLED Stealth"
        }
    }

    public var subtitle: String {
        switch self {
        case .auto: "Graphite dark · Ceramic light"
        case .graphite: "Obsidian frost · Cobalt"
        case .ceramic: "Alabaster glass · Cobalt"
        case .paper: "Cream stone · Terracotta"
        case .oled: "Pure black · Titanium"
        }
    }

    public func resolved(for colorScheme: ColorScheme) -> ThemePalette {
        switch self {
        case .auto:
            return colorScheme == .dark ? .graphite : .ceramic
        case .graphite:
            return .graphite
        case .ceramic:
            return .ceramic
        case .paper:
            return .paper
        case .oled:
            return .oled
        }
    }
}

public struct ThemePalette: Sendable, Equatable {
    public let id: RewordThemeID
    public let isDark: Bool
    public let trayTop: Color
    public let trayBottom: Color
    public let trayBorder: Color
    public let keyTop: Color
    public let keyBottom: Color
    public let keyRim: Color
    public let keyBorder: Color
    public let keyAlt: Color
    public let ink: Color
    public let inkMuted: Color
    public var accent: Color
    public var accentInk: Color
    public let cardBackground: Color
    public let diffBackground: Color
    public let diffInk: Color
    public let padFill: Color

    public static let graphite = ThemePalette(
        id: .graphite,
        isDark: true,
        trayTop: Color(hex: 0x18191E, alpha: 0.94),
        trayBottom: Color(hex: 0x0E0F13, alpha: 0.98),
        trayBorder: .white.opacity(0.10),
        keyTop: .white.opacity(0.15),
        keyBottom: .white.opacity(0.08),
        keyRim: .white.opacity(0.24),
        keyBorder: .white.opacity(0.06),
        keyAlt: .white.opacity(0.06),
        ink: Color(hex: 0xF4F5F7),
        inkMuted: Color(hex: 0xF4F5F7, alpha: 0.52),
        accent: Color(hex: 0x3B82F6),
        accentInk: .white,
        cardBackground: Color(hex: 0x16171C, alpha: 0.86),
        diffBackground: Color(hex: 0x3B82F6, alpha: 0.28),
        diffInk: Color(hex: 0xBFDBFE),
        padFill: .white.opacity(0.04)
    )

    public static let ceramic = ThemePalette(
        id: .ceramic,
        isDark: false,
        trayTop: Color(hex: 0xEBEEF4, alpha: 0.96),
        trayBottom: Color(hex: 0xDEE2EB, alpha: 0.98),
        trayBorder: Color(hex: 0x0F172A, alpha: 0.09),
        keyTop: .white.opacity(0.98),
        keyBottom: .white.opacity(0.86),
        keyRim: .white,
        keyBorder: Color(hex: 0x0F172A, alpha: 0.06),
        keyAlt: Color(hex: 0x0F172A, alpha: 0.07),
        ink: Color(hex: 0x111827),
        inkMuted: Color(hex: 0x111827, alpha: 0.50),
        accent: Color(hex: 0x2563EB),
        accentInk: .white,
        cardBackground: .white.opacity(0.90),
        diffBackground: Color(hex: 0x2563EB, alpha: 0.14),
        diffInk: Color(hex: 0x1D4ED8),
        padFill: .white.opacity(0.65)
    )

    public static let paper = ThemePalette(
        id: .paper,
        isDark: false,
        trayTop: Color(hex: 0xF3EEE7),
        trayBottom: Color(hex: 0xEAE2D7),
        trayBorder: Color(hex: 0x1E1A16, alpha: 0.10),
        keyTop: Color(hex: 0xFCFAF6),
        keyBottom: Color(hex: 0xF7F2EA),
        keyRim: .white.opacity(0.92),
        keyBorder: Color(hex: 0x1E1A16, alpha: 0.08),
        keyAlt: Color(hex: 0x1E1A16, alpha: 0.07),
        ink: Color(hex: 0x1E1A16),
        inkMuted: Color(hex: 0x1E1A16, alpha: 0.48),
        accent: Color(hex: 0xC85A32),
        accentInk: Color(hex: 0xFFFAF5),
        cardBackground: Color(hex: 0xFCF9F4, alpha: 0.92),
        diffBackground: Color(hex: 0xC85A32, alpha: 0.14),
        diffInk: Color(hex: 0xA24220),
        padFill: Color(hex: 0x1E1A16, alpha: 0.04)
    )

    public static let oled = ThemePalette(
        id: .oled,
        isDark: true,
        trayTop: .black,
        trayBottom: .black,
        trayBorder: .white.opacity(0.14),
        keyTop: Color(hex: 0x070709),
        keyBottom: Color(hex: 0x070709),
        keyRim: .white.opacity(0.18),
        keyBorder: .white.opacity(0.12),
        keyAlt: Color(hex: 0x0D0D10),
        ink: Color(hex: 0xFAFAFA),
        inkMuted: Color(hex: 0xFAFAFA, alpha: 0.42),
        accent: Color(hex: 0xF4F4F5),
        accentInk: Color(hex: 0x09090B),
        cardBackground: Color(hex: 0x0C0C0F, alpha: 0.94),
        diffBackground: .white.opacity(0.16),
        diffInk: .white,
        padFill: .white.opacity(0.03)
    )
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
