import SwiftUI

enum AppSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

enum AppRadius {
    static let card: CGFloat = 28
    static let button: CGFloat = 22
    static let pill: CGFloat = 999
}

enum AppTheme {
    static let accent = Color.blue
    static let background = Color(uiColor: .systemGroupedBackground)
    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let subtleBackground = Color(uiColor: .tertiarySystemGroupedBackground)
    static let cardStroke = Color.primary.opacity(0.08)
    static let secondaryText = Color.primary.opacity(0.68)
    static let success = Color.green
    static let warning = Color.orange
}
