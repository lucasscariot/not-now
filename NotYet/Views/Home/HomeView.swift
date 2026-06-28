import SwiftData
import SwiftUI

struct HomeView: View {
    let onAddItem: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var now = Date()

    private let moneyFormatter = MoneyFormatter()

    private var summary: PurchaseSummary {
        PurchaseItemService.summary(for: items, now: now)
    }

    private var waitingItems: [PurchaseItem] {
        items
            .filter { $0.status == .waiting && $0.readyAt > now }
            .sorted { $0.readyAt < $1.readyAt }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header

                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Purchase delay summary")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryText)

                        summaryGrid
                    }

                    WaitingPurchasesView(items: waitingItems, now: now, onAddItem: onAddItem)
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear(perform: refresh)
        }
    }

    private var header: some View {
        HStack(spacing: AppSpacing.md) {
            IconButton(systemName: "gearshape", accessibilityLabel: "Settings") {}
                .disabled(true)
                .opacity(0.45)

            Spacer()

            Text("Purchase Delay Overview")
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Spacer()

            IconButton(systemName: "plus", accessibilityLabel: "Add item", action: onAddItem)
        }
    }

    private var summaryGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: AppSpacing.md),
                GridItem(.flexible(), spacing: AppSpacing.md)
            ],
            spacing: AppSpacing.md
        ) {
            SummaryCardView(
                title: "WAITING",
                value: "\(summary.waitingCount)",
                caption: "cooling down",
                tint: AppTheme.accent
            )

            SummaryCardView(
                title: "NOT BOUGHT",
                value: "\(summary.notBoughtCount)",
                caption: "decided no",
                tint: AppTheme.success
            )

            SummaryCardView(
                title: "BOUGHT",
                value: "\(summary.boughtCount)",
                caption: "decided yes",
                tint: AppTheme.warning
            )

            SummaryCardView(
                title: "SAVED",
                value: moneyFormatter.format(minorUnits: summary.savedMinorUnits, currencyCode: summary.currencyCode),
                caption: "money not spent",
                tint: .purple
            )
        }
    }

    private func refresh() {
        now = Date()
        do {
            try ReadinessService(context: modelContext).updateReadiness(for: items, now: now)
            now = Date()
        } catch {
            assertionFailure("Failed to update purchase readiness: \(error)")
        }
    }
}
