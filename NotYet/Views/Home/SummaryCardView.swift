import SwiftUI

struct SummaryCardView: View {
    let title: String
    let value: String
    let caption: String
    let tint: Color

    var body: some View {
        CardContainer(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(AppTheme.secondaryText)

                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: value)

                Text(caption)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(tint.opacity(0.18))
                    .frame(width: 30, height: 30)
                    .overlay {
                        Circle()
                            .fill(tint)
                            .frame(width: 10, height: 10)
                    }
            }
        }
    }
}
