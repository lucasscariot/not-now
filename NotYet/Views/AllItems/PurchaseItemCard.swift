import SwiftUI

struct PurchaseItemCard: View {
    let item: PurchaseItem
    var now: Date = Date()
    var showsDecisionActions = false
    var showsEarlyNotBoughtAction = false
    var onOpen: (() -> Void)?
    var onBought: (() -> Void)?
    var onNotBought: (() -> Void)?

    private let moneyFormatter = MoneyFormatter()

    var body: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text(item.title)
                            .font(.headline)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        if let priceMinorUnits = item.priceMinorUnits {
                            Text(moneyFormatter.format(minorUnits: priceMinorUnits, currencyCode: item.currencyCode))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }

                    Spacer(minLength: AppSpacing.sm)

                    statusPill
                }

                if showsEarlyNotBoughtAction && item.status == .waiting {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .bottom, spacing: AppSpacing.md) {
                            timelineText

                            Spacer(minLength: AppSpacing.sm)

                            earlyNotBoughtButton
                        }

                        VStack(alignment: .leading, spacing: AppSpacing.sm) {
                            timelineText
                            earlyNotBoughtButton
                        }
                    }
                } else {
                    timelineText
                }

                if !metadataHighlights.isEmpty {
                    HStack(spacing: AppSpacing.sm) {
                        ForEach(metadataHighlights, id: \.self) { systemName in
                            Image(systemName: systemName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }
                }

                if showsDecisionActions {
                    HStack(spacing: AppSpacing.sm) {
                        Button("Bought") {
                            onBought?()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Bought")

                        Button("Not Bought") {
                            onNotBought?()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(AppTheme.success)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Not Bought")
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onOpen?()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(onOpen == nil ? [] : [.isButton])
    }

    private var timelineText: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(primaryTimelineText)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)

            if item.status == .waiting {
                Text("Ready on \(DateFormatting.dateTime(item.readyAt))")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var earlyNotBoughtButton: some View {
        Button {
            onNotBought?()
        } label: {
            Label("Decide no", systemImage: "checkmark.circle")
                .font(.subheadline.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(AppTheme.success)
        .accessibilityLabel("Decide not to buy now")
    }

    private var statusPill: some View {
        Text(statusTitle)
            .font(.caption.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xs)
            .foregroundStyle(statusColor)
            .background(
                Capsule(style: .continuous)
                    .fill(statusColor.opacity(0.16))
            )
    }

    private var statusTitle: String {
        if item.status == .waiting && item.readyAt <= now {
            return PurchaseStatus.readyForDecision.displayTitle
        }

        return item.status.displayTitle
    }

    private var statusColor: Color {
        switch item.status {
        case .waiting:
            return item.readyAt <= now ? AppTheme.warning : AppTheme.accent
        case .readyForDecision:
            return AppTheme.warning
        case .bought:
            return .primary
        case .notBought:
            return AppTheme.success
        }
    }

    private var primaryTimelineText: String {
        switch item.status {
        case .waiting:
            return DateFormatting.readyText(for: item.readyAt, now: now)
        case .readyForDecision:
            return "Ready for decision"
        case .bought:
            return item.decidedAt.map { "Bought on \(DateFormatting.date($0))" } ?? "Bought"
        case .notBought:
            if let priceMinorUnits = item.priceMinorUnits {
                return "Saved \(moneyFormatter.format(minorUnits: priceMinorUnits, currencyCode: item.currencyCode))"
            }

            return item.decidedAt.map { "Decided no on \(DateFormatting.date($0))" } ?? "Not Bought"
        }
    }

    private var metadataHighlights: [String] {
        var highlights: [String] = []

        if item.note != nil {
            highlights.append("note.text")
        }

        if item.productURLString != nil {
            highlights.append("link")
        }

        if !item.imageFileNames.isEmpty {
            highlights.append("photo")
        }

        if !item.motivationTags.isEmpty {
            highlights.append("tag")
        }

        return highlights
    }
}
