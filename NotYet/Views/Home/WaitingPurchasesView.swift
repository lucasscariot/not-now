import SwiftUI

struct WaitingPurchasesView: View {
    let items: [PurchaseItem]
    let now: Date
    let onAddItem: () -> Void
    var onOpen: (PurchaseItem) -> Void = { _ in }
    var onNotBought: (PurchaseItem) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Cooling-off")
                .font(.title3.weight(.bold))

            if items.isEmpty {
                EmptyStateCard(
                    message: "No impulse buys cooling off right now.",
                    buttonTitle: "Pause a purchase",
                    action: onAddItem
                )
            } else {
                VStack(spacing: AppSpacing.md) {
                    ForEach(items) { item in
                        PurchaseItemCard(
                            item: item,
                            now: now,
                            showsEarlyNotBoughtAction: true,
                            onOpen: { onOpen(item) },
                            onNotBought: { onNotBought(item) }
                        )
                    }
                }
            }
        }
    }
}
