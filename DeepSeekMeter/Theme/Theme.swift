import SwiftUI
import UIKit
import CoreText

// MARK: - Colors

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

/// Palette mirrored from the Android Material 3 theme (light / dark).
struct AppColors {
    let primary: Color
    let onPrimary: Color
    let secondary: Color
    let background: Color
    let surface: Color
    let surfaceVariant: Color
    let onSurface: Color
    let onSurfaceVariant: Color
    let error: Color
    let onError: Color
    let errorContainer: Color
    let onErrorContainer: Color
    let outline: Color
    let outlineVariant: Color
    let secondaryContainer: Color
    let onSecondaryContainer: Color

    static let light = AppColors(
        primary: Color(hex: 0xFF1D4ED8),
        onPrimary: Color.white,
        secondary: Color(hex: 0xFF0F766E),
        background: Color(hex: 0xFFF7F8FA),
        surface: Color.white,
        surfaceVariant: Color(hex: 0xFFEEF1F5),
        onSurface: Color(hex: 0xFF171A1F),
        onSurfaceVariant: Color(hex: 0xFF4B5563),
        error: Color(hex: 0xFFB91C1C),
        onError: Color.white,
        errorContainer: Color(hex: 0xFFFEE2E2),
        onErrorContainer: Color(hex: 0xFF7F1D1D),
        outline: Color(hex: 0xFF79747E),
        outlineVariant: Color(hex: 0xFFCAC4D0),
        secondaryContainer: Color(hex: 0xFFE8DEF8),
        onSecondaryContainer: Color(hex: 0xFF1D192B)
    )

    static let dark = AppColors(
        primary: Color(hex: 0xFF8AB4FF),
        onPrimary: Color(hex: 0xFF002B72),
        secondary: Color(hex: 0xFF72D6C9),
        background: Color(hex: 0xFF111318),
        surface: Color(hex: 0xFF191C22),
        surfaceVariant: Color(hex: 0xFF252A33),
        onSurface: Color(hex: 0xFFE6E8EC),
        onSurfaceVariant: Color(hex: 0xFFC2C7D0),
        error: Color(hex: 0xFFFFB4AB),
        onError: Color(hex: 0xFF690005),
        errorContainer: Color(hex: 0xFF93000A),
        onErrorContainer: Color(hex: 0xFFFFDAD6),
        outline: Color(hex: 0xFF938F99),
        outlineVariant: Color(hex: 0xFF49454F),
        secondaryContainer: Color(hex: 0xFF4A4458),
        onSecondaryContainer: Color(hex: 0xFFE8DEF8)
    )

    static func scheme(_ colorScheme: ColorScheme) -> AppColors {
        colorScheme == .dark ? .dark : .light
    }
}

enum ChartColors {
    static let cacheMiss = Color(hex: 0xFF2563EB)
    static let cacheHit = Color(hex: 0xFF0F766E)
    static let output = Color(hex: 0xFF7C3AED)

    static let series: [Color] = [
        Color(hex: 0xFF2563EB), Color(hex: 0xFF0F766E), Color(hex: 0xFF7C3AED), Color(hex: 0xFFB45309),
        Color(hex: 0xFFC2410C), Color(hex: 0xFF0891B2), Color(hex: 0xFF4D7C0F), Color(hex: 0xFF334155),
        Color(hex: 0xFFBE185D), Color(hex: 0xFF15803D), Color(hex: 0xFF4338CA), Color(hex: 0xFF9A3412),
    ]

    static let costSeries: [Color] = [
        Color(hex: 0xFF2563EB), Color(hex: 0xFF0F766E), Color(hex: 0xFF7C3AED), Color(hex: 0xFFB45309),
        Color(hex: 0xFFC2410C), Color(hex: 0xFF0891B2), Color(hex: 0xFF4D7C0F), Color(hex: 0xFF334155),
        Color(hex: 0xFFBE185D), Color(hex: 0xFF15803D),
    ]

    static let heatmapBlues: [Color] = [
        Color(hex: 0xFFEFF6FF), Color(hex: 0xFFBFDBFE), Color(hex: 0xFF60A5FA), Color(hex: 0xFF2563EB), Color(hex: 0xFF1E40AF),
    ]
}

// MARK: - Typography (global font scale + custom font)

enum AppTextStyle {
    case headlineSmall
    case titleLarge
    case titleMedium
    case titleSmall
    case bodyLarge
    case bodyMedium
    case bodySmall
    case labelLarge
    case labelMedium
    case labelSmall

    /// Material 3 default text sizes (sp == pt).
    var pointSize: CGFloat {
        switch self {
        case .headlineSmall: return 24
        case .titleLarge: return 22
        case .titleMedium: return 16
        case .titleSmall: return 14
        case .bodyLarge: return 16
        case .bodyMedium: return 14
        case .bodySmall: return 12
        case .labelLarge: return 14
        case .labelMedium: return 12
        case .labelSmall: return 11
        }
    }

    var defaultWeight: Font.Weight {
        switch self {
        case .titleMedium, .titleSmall, .labelLarge, .labelMedium, .labelSmall:
            return .medium
        default:
            return .regular
        }
    }
}

struct AppFontTheme {
    var scale: CGFloat = 1.0
    var customFontName: String? = nil

    func font(_ style: AppTextStyle, weight: Font.Weight? = nil) -> Font {
        let resolvedWeight = weight ?? style.defaultWeight
        let size = style.pointSize * scale
        if let name = customFontName {
            return Font.custom(name, fixedSize: size).weight(resolvedWeight)
        }
        return Font.system(size: size, weight: resolvedWeight)
    }
}

private struct AppColorsKey: EnvironmentKey {
    static let defaultValue = AppColors.light
}

private struct AppFontKey: EnvironmentKey {
    static let defaultValue = AppFontTheme()
}

private struct AppStringsKey: EnvironmentKey {
    static let defaultValue = L10n.strings(for: "en")
}

extension EnvironmentValues {
    var appColors: AppColors {
        get { self[AppColorsKey.self] }
        set { self[AppColorsKey.self] = newValue }
    }

    var appFont: AppFontTheme {
        get { self[AppFontKey.self] }
        set { self[AppFontKey.self] = newValue }
    }

    var appStrings: AppStrings {
        get { self[AppStringsKey.self] }
        set { self[AppStringsKey.self] = newValue }
    }
}

private struct AppFontModifier: ViewModifier {
    @Environment(\.appFont) private var theme
    let style: AppTextStyle
    let weight: Font.Weight?

    func body(content: Content) -> some View {
        content.font(theme.font(style, weight: weight))
    }
}

extension View {
    /// Applies a Material-3-equivalent text style scaled by the global font
    /// size setting and rendered with the custom font when one is loaded.
    func appFont(_ style: AppTextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(AppFontModifier(style: style, weight: weight))
    }
}

// MARK: - Custom font registration

enum FontRegistry {
    /// Copies the imported custom font directory location.
    static var fontsDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return documents.appendingPathComponent("fonts", isDirectory: true)
    }

    static func url(forFileName fileName: String) -> URL {
        fontsDirectory.appendingPathComponent(fileName)
    }

    /// Registers the font file with CoreText and returns its PostScript name
    /// (the first face for TTC collections). Returns nil when the file is not
    /// a valid font.
    @discardableResult
    static func registerFont(at url: URL) -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descriptors.first,
              let name = CTFontDescriptorCopyAttribute(first, kCTFontNameAttribute) as? String,
              !name.isEmpty else {
            return nil
        }
        var error: Unmanaged<CFError>?
        if !CTFontManagerRegisterFontsForURL(url as CFURL, .persistent, &error) {
            // Already registered is fine; any other failure means the font
            // could not be activated.
            if let cfError = error?.takeRetainedValue() {
                let code = CFErrorGetCode(cfError)
                if code != 105 { // kCTFontManagerErrorAlreadyRegistered
                    return nil
                }
            }
        }
        return name
    }

    static func unregisterFont(at url: URL) {
        CTFontManagerUnregisterFontsForURL(url as CFURL, .persistent, nil)
    }

    /// Removes every previously imported custom font file.
    static func removeAllFontFiles() {
        let manager = FileManager.default
        if let files = try? manager.contentsOfDirectory(at: fontsDirectory, includingPropertiesForKeys: nil) {
            for file in files {
                unregisterFont(at: file)
                try? manager.removeItem(at: file)
            }
        }
    }

    /// Resolves and registers the custom font referenced by settings.
    static func resolveCustomFont(fileName: String?) -> String? {
        guard let fileName = fileName, !fileName.isEmpty else { return nil }
        let url = self.url(forFileName: fileName)
        return registerFont(at: url)
    }
}
