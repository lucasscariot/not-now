import SwiftUI
import UIKit

struct AppIconCard: View {
    @State private var selectedIcon = AppIconOption(alternateIconName: UIApplication.shared.alternateIconName)
    @State private var isChanging = false
    @State private var didFail = false

    var body: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("App icon")
                    .font(.headline)

                HStack(spacing: AppSpacing.lg) {
                    ForEach(AppIconOption.allCases) { option in
                        AppIconButton(option: option, isSelected: option == selectedIcon) {
                            select(option)
                        }
                    }
                }
                .disabled(isChanging)

                if didFail {
                    Text("The icon could not be changed. Try again.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
        }
    }

    private func select(_ option: AppIconOption) {
        guard option != selectedIcon, !isChanging else { return }
        isChanging = true
        didFail = false

        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(option.alternateIconName)
            } catch {
                didFail = true
            }
            selectedIcon = AppIconOption(alternateIconName: UIApplication.shared.alternateIconName)
            isChanging = false
        }
    }
}

private struct AppIconButton: View {
    let option: AppIconOption
    let isSelected: Bool
    let action: () -> Void

    private let iconShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.sm) {
                Image(option.previewImageName)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .clipShape(iconShape)
                    .padding(AppSpacing.xs)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(isSelected ? AppTheme.accent : .clear, lineWidth: 2)
                    }

                Text(option.title)
                    .font(.footnote.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : AppTheme.secondaryText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.title) app icon")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
