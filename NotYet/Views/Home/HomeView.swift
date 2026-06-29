import SwiftData
import SwiftUI

struct HomeView: View {
    let onAddItem: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var now = Date()
    @State private var selectedItem: PurchaseItem?
    @State private var isShowingSettings = false

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var defaultCurrencyCode = AppPreferences.defaultCurrencyCode

    private let moneyFormatter = MoneyFormatter()

    private var summary: PurchaseSummary {
        PurchaseItemService.summary(for: items, now: now, currencyCode: defaultCurrencyCode)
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
                        Text("Impulse buying summary")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryText)

                        summaryGrid
                    }

                    WaitingPurchasesView(
                        items: waitingItems,
                        now: now,
                        onAddItem: onAddItem,
                        onOpen: openItem,
                        onNotBought: markNotBought
                    )
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear(perform: refresh)
            .sheet(item: $selectedItem) { item in
                ItemDetailView(item: item) {
                    selectedItem = nil
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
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

    private func openItem(_ item: PurchaseItem) {
        selectedItem = item
    }

    private func markNotBought(_ item: PurchaseItem) {
        cancelReminder(for: item)

        do {
            try PurchaseItemService(context: modelContext).markNotBought(item)
            now = Date()
        } catch {
            assertionFailure("Failed to mark item not bought: \(error)")
        }
    }

    private func cancelReminder(for item: PurchaseItem) {
        guard let identifier = item.notificationIdentifier else { return }
        NotificationService.shared.cancelReminder(identifier: identifier)
    }
}
