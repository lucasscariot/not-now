import Foundation
import SwiftData

enum PurchaseItemServiceError: LocalizedError, Equatable {
    case emptyTitle
    case negativePrice

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Add a title before starting the wait."
        case .negativePrice:
            return "Price cannot be negative."
        }
    }
}

@MainActor
final class PurchaseItemService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func createItem(
        title: String,
        priceMinorUnits: Int?,
        currencyCode: String = "EUR",
        waitOption: WaitOption,
        now: Date = Date()
    ) throws -> PurchaseItem {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw PurchaseItemServiceError.emptyTitle }
        if let priceMinorUnits, priceMinorUnits < 0 {
            throw PurchaseItemServiceError.negativePrice
        }

        let item = PurchaseItem(
            title: trimmedTitle,
            priceMinorUnits: priceMinorUnits,
            currencyCode: currencyCode,
            status: .waiting,
            waitOption: waitOption,
            createdAt: now,
            readyAt: waitOption.readyDate(from: now)
        )

        context.insert(item)
        try context.save()
        return item
    }

    func markBought(_ item: PurchaseItem, decidedAt: Date = Date()) throws {
        item.status = .bought
        item.decidedAt = decidedAt
        try context.save()
    }

    func markNotBought(_ item: PurchaseItem, decidedAt: Date = Date()) throws {
        item.status = .notBought
        item.decidedAt = decidedAt
        try context.save()
    }

    func delete(_ item: PurchaseItem) throws {
        context.delete(item)
        try context.save()
    }

    static func summary(
        for items: [PurchaseItem],
        now: Date = Date(),
        currencyCode: String = "EUR"
    ) -> PurchaseSummary {
        let waitingCount = items.filter { $0.status == .waiting && $0.readyAt > now }.count
        let readyCount = items.filter { $0.status == .readyForDecision || ($0.status == .waiting && $0.readyAt <= now) }.count
        let boughtCount = items.filter { $0.status == .bought }.count
        let notBoughtItems = items.filter { $0.status == .notBought }
        let savedMinorUnits = notBoughtItems.reduce(0) { total, item in
            total + (item.priceMinorUnits ?? 0)
        }

        return PurchaseSummary(
            waitingCount: waitingCount,
            readyCount: readyCount,
            boughtCount: boughtCount,
            notBoughtCount: notBoughtItems.count,
            savedMinorUnits: savedMinorUnits,
            currencyCode: currencyCode
        )
    }
}
