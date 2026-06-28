import Foundation

enum AppTab: Hashable {
    case home
    case allItems
}

@MainActor
final class AppRouter: ObservableObject {
    @Published var selectedTab: AppTab = .home
    @Published var highlightedItemID: UUID?

    func openAllItems(itemID: UUID? = nil) {
        highlightedItemID = itemID
        selectedTab = .allItems
    }
}
