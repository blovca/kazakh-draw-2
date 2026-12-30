import Foundation
import SwiftUI
import UIKit

public enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case classic = "classic"
    case dark = "dark"
    case light = "light"
    case oled = "oled"
    case neon = "neon"
    case pastel = "pastel"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classic: return "Классическая"
        case .dark: return "Тёмная"
        case .light: return "Светлая"
        case .oled: return "OLED-чёрная"
        case .neon: return "Неон"
        case .pastel: return "Пастель"
        }
    }

    public var palette: ThemePalette {
        switch self {
        case .classic:
            return ThemePalette(
                windowBg: CodableColor(hex: "#2D3138"),
                panelBg: CodableColor(hex: "#3A404A"),
                panelBorder: CodableColor(hex: "#586272"),
                textPrimary: CodableColor(hex: "#F5F7FA"),
                textSecondary: CodableColor(hex: "#B5C0CE"),
                defaultAccent: CodableColor(hex: "#00AFCA"),
                canvasOuterBg: CodableColor(hex: "#252930"),
                danger: CodableColor(hex: "#E5534B"),
                isLight: false
            )
        case .dark:
            return ThemePalette(
                windowBg: CodableColor(hex: "#16181D"),
                panelBg: CodableColor(hex: "#22262E"),
                panelBorder: CodableColor(hex: "#343B47"),
                textPrimary: CodableColor(hex: "#F2F4F8"),
                textSecondary: CodableColor(hex: "#9AA4B2"),
                defaultAccent: CodableColor(hex: "#4C9AFF"),
                canvasOuterBg: CodableColor(hex: "#111317"),
                danger: CodableColor(hex: "#FF5C5C"),
                isLight: false
            )
        case .light:
            return ThemePalette(
                windowBg: CodableColor(hex: "#EEF1F5"),
                panelBg: CodableColor(hex: "#FFFFFF"),
                panelBorder: CodableColor(hex: "#D0D7E2"),
                textPrimary: CodableColor(hex: "#18202C"),
                textSecondary: CodableColor(hex: "#5A6577"),
                defaultAccent: CodableColor(hex: "#007AFF"),
                canvasOuterBg: CodableColor(hex: "#DCE2EC"),
                danger: CodableColor(hex: "#DC2626"),
                isLight: true
            )
        case .oled:
            return ThemePalette(
                windowBg: CodableColor(hex: "#000000"),
                panelBg: CodableColor(hex: "#0B0B0D"),
                panelBorder: CodableColor(hex: "#232329"),
                textPrimary: CodableColor(hex: "#FFFFFF"),
                textSecondary: CodableColor(hex: "#8E8E93"),
                defaultAccent: CodableColor(hex: "#FEC50C"),
                canvasOuterBg: CodableColor(hex: "#000000"),
                danger: CodableColor(hex: "#FF453A"),
                isLight: false
            )
        case .neon:
            return ThemePalette(
                windowBg: CodableColor(hex: "#0C0A1E"),
                panelBg: CodableColor(hex: "#161133"),
                panelBorder: CodableColor(hex: "#00F5D4"),
                textPrimary: CodableColor(hex: "#F4F2FF"),
                textSecondary: CodableColor(hex: "#B4A7F5"),
                defaultAccent: CodableColor(hex: "#FF2E97"),
                canvasOuterBg: CodableColor(hex: "#070514"),
                danger: CodableColor(hex: "#FF3864"),
                isLight: false
            )
        case .pastel:
            return ThemePalette(
                windowBg: CodableColor(hex: "#FAF3F0"),
                panelBg: CodableColor(hex: "#FFF9F6"),
                panelBorder: CodableColor(hex: "#E8CFC8"),
                textPrimary: CodableColor(hex: "#3E3235"),
                textSecondary: CodableColor(hex: "#7D6A6E"),
                defaultAccent: CodableColor(hex: "#E68AA1"),
                canvasOuterBg: CodableColor(hex: "#EFE5E1"),
                danger: CodableColor(hex: "#E06B6B"),
                isLight: true
            )
        }
    }
}

public struct ThemePalette: Equatable {
    public var windowBg: CodableColor
    public var panelBg: CodableColor
    public var panelBorder: CodableColor
    public var textPrimary: CodableColor
    public var textSecondary: CodableColor
    public var defaultAccent: CodableColor
    public var canvasOuterBg: CodableColor
    public var danger: CodableColor
    public var isLight: Bool
}

public enum ButtonCornerStyle: String, Codable, CaseIterable, Identifiable {
    case sharp = "sharp"
    case medium = "medium"
    case capsule = "capsule"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .sharp: return "Острые"
        case .medium: return "Средние"
        case .capsule: return "Капсульные"
        }
    }
    public func radius(forSize size: CGFloat) -> CGFloat {
        switch self {
        case .sharp: return 4
        case .medium: return 11
        case .capsule: return size / 2
        }
    }
}

public enum IconStyle: String, Codable, CaseIterable, Identifiable {
    case outlined = "outlined"
    case filled = "filled"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .outlined: return "Контурные"
        case .filled: return "Залитые"
        }
    }
}

public enum ToolbarPlacement: String, Codable, CaseIterable, Identifiable {
    case left = "left"
    case right = "right"
    case floating = "floating"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .left: return "Слева"
        case .right: return "Справа"
        case .floating: return "Плавающая"
        }
    }
}

public enum GridStyle: String, Codable, CaseIterable, Identifiable {
    case off = "off"
    case lines = "lines"
    case dots = "dots"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .off: return "Выкл"
        case .lines: return "Клетки"
        case .dots: return "Точки"
        }
    }
}

/// Complete live-applied appearance settings saved locally in UserDefaults.
public struct AppearanceSettings: Codable, Equatable {
    // Theme & colors
    public var theme: AppTheme = .classic
    public var useCustomAccent: Bool = false
    public var customAccentColor: CodableColor = .kazakhSky

    // Panel look
    public var cornerStyle: ButtonCornerStyle = .medium
    public var panelOpacity: Double = 0.90
    public var enableBlur: Bool = true
    public var iconStyle: IconStyle = .outlined

    // Workspace layout
    public var toolbarPlacement: ToolbarPlacement = .left
    public var toolbarButtonSize: Double = 46
    public var timelineHeight: Double = 88
    public var showGuides: Bool = true
    public var showFPSCounter: Bool = true
    public var showLabels: Bool = true

    // Canvas & bones customization
    public var gridStyle: GridStyle = .lines
    public var gridColor: CodableColor = CodableColor(hex: "#94A3B8", alpha: 0.35)
    public var gridSpacing: Double = 50
    public var pivotRadius: Double = 10
    public var pivotRootColor: CodableColor = CodableColor(hex: "#FF5A5F")
    public var pivotBoneColor: CodableColor = CodableColor(hex: "#00AFCA")
    public var pivotSelectedColor: CodableColor = CodableColor(hex: "#FEC50C")
    public var pivotIKColor: CodableColor = CodableColor(hex: "#A855F7")

    // Onion skin customization
    public var onionPrevColor: CodableColor = CodableColor(hex: "#FF4D4F")
    public var onionNextColor: CodableColor = CodableColor(hex: "#2ECC71")
    public var onionOpacity: Double = 0.32

    public static let classicDefault = AppearanceSettings()

    public var palette: ThemePalette { theme.palette }
    public var activeAccent: CodableColor {
        useCustomAccent ? customAccentColor : theme.palette.defaultAccent
    }
    public var colorScheme: ColorScheme {
        theme.palette.isLight ? .light : .dark
    }

    public func buttonCornerRadius(for height: CGFloat) -> CGFloat {
        cornerStyle.radius(forSize: height)
    }

    public func symbolName(_ base: String) -> String {
        switch iconStyle {
        case .outlined:
            return base
        case .filled:
            // Only append ".fill" for symbols known to support it; fallback handled cleanly via UIImage check.
            let candidate = base.hasSuffix(".fill") ? base : base + ".fill"
            return UIImage(systemName: candidate) != nil ? candidate : base
        }
    }

    private static let storageKey = "kz.kazakhdraw2.appearance.v1"

    public static func load() -> AppearanceSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(AppearanceSettings.self, from: data) else {
            return .classicDefault
        }
        return decoded
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
