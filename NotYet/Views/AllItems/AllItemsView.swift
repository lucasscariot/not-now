import SwiftData
import SwiftUI

struct AllItemsView: View {
    let onAddItem: () -> Void

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var router: AppRouter
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var now = Date()
    @State private var selectedItem: PurchaseItem?
    @State private var decisionFeedback: DecisionFeedback?

    private var readyItems: [PurchaseItem] {
        items
            .filter { $0.status == .readyForDecision || ($0.status == .waiting && $0.readyAt <= now) }
            .sorted { $0.readyAt < $1.readyAt }
    }

    private var waitingItems: [PurchaseItem] {
        items
            .filter { $0.status == .waiting && $0.readyAt > now }
            .sorted { $0.readyAt < $1.readyAt }
    }

    private var decidedItems: [PurchaseItem] {
        items
            .filter { $0.status.isDecided }
            .sorted { ($0.decidedAt ?? .distantPast) > ($1.decidedAt ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header
                    introCard

                    ItemSectionView(
                        title: "Ready for decision",
                        emptyMessage: "Nothing ready for a decision yet.",
                        items: readyItems,
                        now: now,
                        showsDecisionActions: true,
                        onOpen: openItem,
                        onBought: markBought,
                        onNotBought: markNotBought
                    )

                    ItemSectionView(
                        title: "Waiting",
                        emptyMessage: "No impulse buys cooling off right now.",
                        items: waitingItems,
                        now: now,
                        showsEarlyNotBoughtAction: true,
                        onOpen: openItem,
                        onNotBought: markNotBought
                    )

                    ItemSectionView(
                        title: "Decided",
                        emptyMessage: "Your decisions will show up here.",
                        items: decidedItems,
                        now: now,
                        onOpen: openItem
                    )
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear {
                refresh()
                openHighlightedItemIfNeeded()
            }
            .onChange(of: router.highlightedItemID) { _, highlightedItemID in
                guard highlightedItemID != nil else { return }
                openHighlightedItemIfNeeded()
            }
            .sheet(item: $selectedItem) { item in
                ItemDetailView(item: item) {
                    selectedItem = nil
                }
            }
            .decisionFeedbackOverlay($decisionFeedback)
        }
    }

    private var header: some View {
        HStack(spacing: AppSpacing.md) {
            Spacer()
                .frame(width: 44, height: 44)

            Spacer()

            Text("Impulse log")
                .font(.headline)

            Spacer()

            IconButton(systemName: "plus", accessibilityLabel: "Add item", action: onAddItem)
        }
    }

    private var introCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("All activity")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                Text("Everything paused and decided.")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)

                Text("Track impulse buys before they become spending.")
                    .font(.body)
                    .foregroundStyle(AppTheme.secondaryText)
            }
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

    private func markBought(_ item: PurchaseItem) {
        cancelReminder(for: item)

        do {
            try PurchaseItemService(context: modelContext).markBought(item)
            now = Date()
            presentDecisionFeedback(.bought(), binding: $decisionFeedback)
        } catch {
            assertionFailure("Failed to mark item bought: \(error)")
        }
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

    private func openItem(_ item: PurchaseItem) {
        selectedItem = item
    }

    private func openHighlightedItemIfNeeded() {
        guard let highlightedItemID = router.highlightedItemID else { return }
        selectedItem = items.first { $0.id == highlightedItemID }
        router.highlightedItemID = nil
    }
}
