import SwiftUI

struct WaitOptionPicker: View {
    @Binding var selectedOption: WaitOption
    var options: [WaitOption] = WaitOption.allCases

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: AppSpacing.sm),
                GridItem(.flexible(), spacing: AppSpacing.sm)
            ],
            spacing: AppSpacing.sm
        ) {
            ForEach(options) { option in
                Button {
                    selectedOption = option
                } label: {
                    VStack(spacing: AppSpacing.xs) {
                        Text(option.title)
                            .font(.headline)

                        Text(option.subtitle)
                            .font(.caption)
                            .foregroundStyle(option == selectedOption ? .white.opacity(0.82) : AppTheme.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 70)
                    .foregroundStyle(option == selectedOption ? .white : .primary)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(option == selectedOption ? AppTheme.accent : AppTheme.subtleBackground)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.title), \(option.subtitle)")
                .accessibilityAddTraits(option == selectedOption ? [.isSelected] : [])
            }
        }
    }
}
