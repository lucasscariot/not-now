import Foundation
import SwiftData

@MainActor
final class ReadinessService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func updateReadiness(for items: [PurchaseItem], now: Date = Date()) throws -> Int {
        var updatedCount = 0

        for item in items where item.status == .waiting && item.readyAt <= now {
            item.status = .readyForDecision
            updatedCount += 1
        }

        if updatedCount > 0 {
            try context.save()
        }

        return updatedCount
    }
}
