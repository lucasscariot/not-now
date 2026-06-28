import SwiftUI

struct PriceInputView: View {
    @Binding var value: String
    let isValid: Bool
    var currencyCode = "EUR"

    private let moneyFormatter = MoneyFormatter()

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Price (optional)")
                .font(.subheadline.weight(.semibold))

            HStack(spacing: AppSpacing.sm) {
                TextField("0.00", text: $value)
                    .keyboardType(.decimalPad)
                    .textInputAutocapitalization(.never)
                    .font(.title3.weight(.semibold))
                    .accessibilityLabel("Price optional")

                Text(moneyFormatter.currencyDisplay(currencyCode: currencyCode))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .padding(AppSpacing.md)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(AppTheme.subtleBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isValid ? Color.clear : Color.red.opacity(0.8), lineWidth: 1)
            )

            if !isValid {
                Text("Enter a valid price.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
