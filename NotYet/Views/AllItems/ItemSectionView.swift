import SwiftUI

struct ItemSectionView: View {
    let title: String
    let emptyMessage: String
    let items: [PurchaseItem]
    let now: Date
    var showsDecisionActions = false
    var showsEarlyNotBoughtAction = false
    var onOpen: (PurchaseItem) -> Void = { _ in }
    var onBought: (PurchaseItem) -> Void = { _ in }
    var onNotBought: (PurchaseItem) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text(title)
                .font(.title3.weight(.bold))

            if items.isEmpty {
                EmptyStateCard(message: emptyMessage)
            } else {
                VStack(spacing: AppSpacing.md) {
                    ForEach(items) { item in
                        PurchaseItemCard(
                            item: item,
                            now: now,
                            showsDecisionActions: showsDecisionActions,
                            showsEarlyNotBoughtAction: showsEarlyNotBoughtAction,
                            onOpen: { onOpen(item) },
                            onBought: { onBought(item) },
                            onNotBought: { onNotBought(item) }
                        )
                    }
                }
            }
        }
    }
}
