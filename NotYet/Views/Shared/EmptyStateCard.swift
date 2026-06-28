import SwiftUI

struct EmptyStateCard: View {
    let message: String
    var buttonTitle: String?
    var action: (() -> Void)?

    var body: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)

                if let buttonTitle, let action {
                    Button(action: action) {
                        Label(buttonTitle, systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .accessibilityLabel(buttonTitle)
                }
            }
        }
    }
}
