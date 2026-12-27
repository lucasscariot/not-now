import SwiftData
import SwiftUI

struct HomeView: View {
    let onAddItem: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var now = Date()
    @State private var selectedItem: PurchaseItem?
    @State private var isShowingSettings = false
    @State private var decisionFeedback: DecisionFeedback?
    @State private var exchangeRates: ExchangeRateTable?
    @State private var fusePhase = FuseMoment.Phase.idle

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var mainCurrencyCode = AppPreferences.defaultCurrencyCode
    @AppStorage(AppPreferences.hasCompletedFirstCaptureKey) private var hasCompletedFirstCapture = false

    private let moneyFormatter = MoneyFormatter()
    private let exchangeRateService = ExchangeRateService()

    private var summary: PurchaseSummary {
        PurchaseItemService.summary(
            for: items,
            now: now,
            currencyCode: mainCurrencyCode,
            exchangeRates: exchangeRates
        )
    }

    private var waitingItems: [PurchaseItem] {
        items
            .filter { $0.status == .waiting && $0.readyAt > now }
            .sorted { $0.readyAt < $1.readyAt }
    }

    private var isFirstUse: Bool {
        items.isEmpty && !hasCompletedFirstCapture
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header

                    if isFirstUse {
                        FirstUseCard(onAddItem: onAddItem)
                    } else {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            Text("Impulse buying summary")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.secondaryText)

                            budgetSummaryGrid

                            if let exchangeRateStatusText {
                                Text(exchangeRateStatusText)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                        }

                        WaitingPurchasesView(
                            items: waitingItems,
                            now: now,
                            onAddItem: onAddItem,
                            onOpen: openItem,
                            onNotBought: markNotBought
                        )
                    }
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear(perform: refresh)
            .task(id: mainCurrencyCode) {
                exchangeRates = await exchangeRateService.loadLatest()
            }
            .sheet(item: $selectedItem) { item in
                ItemDetailView(item: item) {
                    selectedItem = nil
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
            .decisionFeedbackOverlay($decisionFeedback)
            .overlay {
                FuseOverlay(phase: $fusePhase)
            }
        }
    }

    private var header: some View {
        HStack(spacing: AppSpacing.md) {
            IconButton(systemName: "gearshape", accessibilityLabel: "Settings") {
                isShowingSettings = true
            }

            Spacer()

            Text("Not Now")
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .lightsFuseWhenHeld($fusePhase)

            Spacer()

            IconButton(systemName: "plus", accessibilityLabel: "Add item", action: onAddItem)
        }
    }

    private var budgetSummaryGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: AppSpacing.md),
                GridItem(.flexible(), spacing: AppSpacing.md)
            ],
            spacing: AppSpacing.md
        ) {
            SummaryCardView(
                title: "AT STAKE",
                value: formattedTotal(
                    summary.pendingMinorUnits,
                    originalAmounts: summary.pendingAmountsByCurrency,
                    usesConversion: summary.pendingUsesCurrencyConversion
                ),
                caption: itemCountCaption(for: summary.waitingCount + summary.readyCount, singular: "pending item", plural: "pending items"),
                tint: AppTheme.accent
            )

            SummaryCardView(
                title: "SAVED",
                value: formattedTotal(
                    summary.savedMinorUnits,
                    originalAmounts: summary.savedAmountsByCurrency,
                    usesConversion: summary.savedUsesCurrencyConversion
                ),
                caption: itemCountCaption(for: summary.notBoughtCount, singular: "item not bought", plural: "items not bought"),
                tint: AppTheme.success
            )
        }
    }

    private var exchangeRateStatusText: String? {
        guard summary.usesCurrencyConversion else { return nil }

        if summary.hasUnavailableConversion {
            return "Exchange rates unavailable · showing original currencies"
        }

        guard let effectiveDate = exchangeRates?.effectiveDate else { return nil }
        return "Converted to \(summary.currencyCode) · ECB rates \(DateFormatting.date(effectiveDate))"
    }

    private func formattedTotal(
        _ minorUnits: Int?,
        originalAmounts: [String: Int],
        usesConversion: Bool
    ) -> String {
        if let minorUnits {
            let formatted = moneyFormatter.format(minorUnits: minorUnits, currencyCode: summary.currencyCode)
            return usesConversion ? "≈ \(formatted)" : formatted
        }

        let nativeTotals = originalAmounts
            .sorted { $0.key < $1.key }
            .map { moneyFormatter.format(minorUnits: $0.value, currencyCode: $0.key) }

        return nativeTotals.isEmpty
            ? moneyFormatter.format(minorUnits: 0, currencyCode: summary.currencyCode)
            : nativeTotals.joined(separator: " + ")
    }

    private func itemCountCaption(for count: Int, singular: String, plural: String) -> String {
        "\(count) \(count == 1 ? singular : plural)"
    }

    private func refresh() {
        if !items.isEmpty {
            hasCompletedFirstCapture = true
        }

        now = Date()
        do {
            try ReadinessService(context: modelContext).updateReadiness(for: items, now: now)
            now = Date()
        } catch {
            assertionFailure("Failed to update purchase readiness: \(error)")
        }
    }

    private func openItem(_ item: PurchaseItem) {
        selectedItem = item
    }

    private func markNotBought(_ item: PurchaseItem) {
        cancelReminder(for: item)

        do {
            try PurchaseItemService(context: modelContext).markNotBought(item)
            now = Date()
            presentDecisionFeedback(
                .notBought(item: item, items: items),
                binding: $decisionFeedback
            )
        } catch {
            assertionFailure("Failed to mark item not bought: \(error)")
        }
    }

    private func cancelReminder(for item: PurchaseItem) {
        guard let identifier = item.notificationIdentifier else { return }
        NotificationService.shared.cancelReminder(identifier: identifier)
    }
}

private struct FirstUseCard: View {
    let onAddItem: () -> Void

    var body: some View {
        CardContainer(padding: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                Image(systemName: "hand.raised.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 52, height: 52)
                    .background(
                        Circle()
                            .fill(AppTheme.accent.opacity(0.14))
                    )

                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Pause the impulse. Decide later.")
                        .font(.title2.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Give the urge time to cool down before it becomes spending.")
                        .font(.body)
                        .foregroundStyle(AppTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    FirstUseStep(
                        systemName: "square.and.pencil",
                        title: "Save it",
                        detail: "Capture what you want in seconds."
                    )
                    FirstUseStep(
                        systemName: "clock",
                        title: "Wait",
                        detail: "Let the initial urge pass."
                    )
                    FirstUseStep(
                        systemName: "checkmark.circle",
                        title: "Decide",
                        detail: "Come back with a clearer head."
                    )
                }

                Label("No account. Your purchase log stays on this device.", systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: "Pause my first purchase", action: onAddItem)
            }
        }
    }
}

private struct FirstUseStep: View {
    let systemName: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(title)
                    .font(.subheadline.weight(.semibold))

                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }
}
