import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L10n.t("Systemowy")
        case .light: return L10n.t("Jasny")
        case .dark: return L10n.t("Ciemny")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    static let volvoBackground = Color(
        light: UIColor(red: 0.76, green: 0.76, blue: 0.77, alpha: 1),
        dark: UIColor(red: 0.76, green: 0.76, blue: 0.77, alpha: 1)
    )
    static let volvoSurface = Color(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.082, green: 0.102, blue: 0.129, alpha: 1)
    )
    static let volvoSurfaceVariant = Color(
        light: UIColor(red: 0.91, green: 0.93, blue: 0.95, alpha: 1),
        dark: UIColor(red: 0.118, green: 0.145, blue: 0.180, alpha: 1)
    )
    static let volvoAccent = Color(
        light: UIColor(red: 0.88, green: 0.58, blue: 0.0, alpha: 1),
        dark: UIColor(red: 1.0, green: 0.694, blue: 0.0, alpha: 1)
    )
    static let volvoOnSurface = Color(
        light: UIColor(red: 0.08, green: 0.10, blue: 0.13, alpha: 1),
        dark: UIColor(red: 0.91, green: 0.93, blue: 0.95, alpha: 1)
    )
    static let volvoMuted = Color(
        light: UIColor(red: 0.37, green: 0.42, blue: 0.47, alpha: 1),
        dark: UIColor(red: 0.60, green: 0.65, blue: 0.70, alpha: 1)
    )
    static let volvoSuccess = Color(
        light: UIColor(red: 0.13, green: 0.55, blue: 0.30, alpha: 1),
        dark: UIColor(red: 0.30, green: 0.85, blue: 0.48, alpha: 1)
    )
    static let volvoError = Color(
        light: UIColor(red: 0.78, green: 0.12, blue: 0.16, alpha: 1),
        dark: UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1)
    )

    private init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Color.volvoSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func cardStyle() -> some View {
        modifier(CardBackground())
    }
}
