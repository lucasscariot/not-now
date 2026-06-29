import Foundation

struct PurchaseSummary: Equatable {
    let waitingCount: Int
    let readyCount: Int
    let boughtCount: Int
    let notBoughtCount: Int
    let pendingMinorUnits: Int
    let savedMinorUnits: Int
    let currencyCode: String
}
