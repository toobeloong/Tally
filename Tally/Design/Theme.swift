import SwiftUI

enum Theme {
    static let sidebarWidth: CGFloat = 250
    static let contentIdealWidth: CGFloat = 440
    static let detailIdealWidth: CGFloat = 520

    static let sectionSpacing: CGFloat = 18

    static let titleFont = Font.system(size: 22, weight: .bold)
    static let contentTitleFont = Font.system(size: 20, weight: .semibold)
    static let bodyFont = Font.system(size: 14)
    static let captionFont = Font.system(size: 12)
    static let microFont = Font.system(size: 11)

    static func tint(for bucket: WhenBucket) -> Color {
        switch bucket {
        case .inbox: .blue
        case .today: .orange
        case .upcoming: .red
        case .anytime: .teal
        case .someday: .brown
        case .logbook: .green
        }
    }

    static var systemWindowBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    static var systemCardBackground: Color {
        #if os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    static var systemRowHover: Color {
        Color.primary.opacity(0.06)
    }
}

enum ThemePreset: String, CaseIterable, Identifiable {
    case classic
    case business
    case midnight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: "经典"
        case .business: "商务"
        case .midnight: "深色"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: "跟随系统外观"
        case .business: "浅色 · 商务蓝 · 紧凑"
        case .midnight: "深色 · 靛蓝 · 高对比"
        }
    }

    var systemImage: String {
        switch self {
        case .classic: "circle.lefthalf.filled"
        case .business: "briefcase"
        case .midnight: "moon.stars"
        }
    }

    static let storageKey = "FlowTask.themePreset"

    static var stored: ThemePreset {
        ThemePreset(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .classic
    }

    func store() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

struct AppTheme: Equatable {
    var preset: ThemePreset
    var colorScheme: ColorScheme?
    var accent: Color
    var cornerRadius: CGFloat
    var rowVerticalPadding: CGFloat
    var windowBackground: Color
    var cardBackground: Color
    var rowHoverBackground: Color

    init(preset: ThemePreset) {
        self.preset = preset
        switch preset {
        case .classic:
            colorScheme = nil
            accent = .accentColor
            cornerRadius = 10
            rowVerticalPadding = 7
            windowBackground = Theme.systemWindowBackground
            cardBackground = Theme.systemCardBackground
            rowHoverBackground = Theme.systemRowHover
        case .business:
            colorScheme = .light
            accent = Color(hex: "1F4E8C")
            cornerRadius = 8
            rowVerticalPadding = 6
            windowBackground = Color(hex: "F5F7FA")
            cardBackground = .white
            rowHoverBackground = Color(hex: "E7EDF5")
        case .midnight:
            colorScheme = .dark
            accent = Color(hex: "7C93FF")
            cornerRadius = 10
            rowVerticalPadding = 7
            windowBackground = Theme.systemWindowBackground
            cardBackground = Theme.systemCardBackground
            rowHoverBackground = .white.opacity(0.08)
        }
    }
}

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme(preset: .classic)
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        var red: Double = 0.5
        var green: Double = 0.5
        var blue: Double = 0.5
        var alpha: Double = 1

        switch cleaned.count {
        case 8:
            alpha = Double((value & 0xFF00_0000) >> 24) / 255
            red = Double((value & 0x00FF_0000) >> 16) / 255
            green = Double((value & 0x0000_FF00) >> 8) / 255
            blue = Double(value & 0x0000_00FF) / 255
        case 6:
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
        default:
            break
        }

        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
