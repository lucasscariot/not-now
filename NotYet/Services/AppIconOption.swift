import Foundation

/// The Home Screen icons people can choose from in Settings.
enum AppIconOption: String, CaseIterable, Identifiable {
    case original
    case newYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: "Original"
        case .newYear: "New Year"
        }
    }

    /// The asset catalog name iOS expects; `nil` selects the primary icon.
    var alternateIconName: String? {
        switch self {
        case .original: nil
        case .newYear: "AppIcon-NewYear"
        }
    }

    var previewImageName: String {
        switch self {
        case .original: "IconPreview"
        case .newYear: "IconPreview-NewYear"
        }
    }

    /// Falls back to the primary icon when a stored name no longer exists.
    init(alternateIconName: String?) {
        self = Self.allCases.first { $0.alternateIconName == alternateIconName } ?? .original
    }
}
