import SwiftUI

struct WaitingPurchasesView: View {
    let items: [PurchaseItem]
    let now: Date
    let onAddItem: () -> Void
    var onOpen: (PurchaseItem) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Waiting Purchases")
                .font(.title3.weight(.bold))

            if items.isEmpty {
                EmptyStateCard(
                    message: "No items waiting right now.",
                    buttonTitle: "Add an item",
                    action: onAddItem
                )
            } else {
                VStack(spacing: AppSpacing.md) {
                    ForEach(items) { item in
                        PurchaseItemCard(item: item, now: now, onOpen: { onOpen(item) })
                    }
                }
            }
        }
    }
}
