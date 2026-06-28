import Foundation

enum PurchaseStatus: String, Codable, CaseIterable, Identifiable {
    case waiting
    case readyForDecision
    case bought
    case notBought

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .waiting:
            return "Waiting"
        case .readyForDecision:
            return "Ready"
        case .bought:
            return "Bought"
        case .notBought:
            return "Not Bought"
        }
    }

    var isDecided: Bool {
        self == .bought || self == .notBought
    }
}
