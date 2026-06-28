import SwiftData
import XCTest
@testable import NotYet

@MainActor
final class PurchaseItemServiceTests: XCTestCase {
    func testCreateItemTrimsTitleStoresPriceAndWaitWindow() throws {
        let context = try makeContext()
        let now = Date(timeIntervalSince1970: 10_000)
        let service = PurchaseItemService(context: context)

        let item = try service.createItem(
            title: "  Linen shirt  ",
            priceMinorUnits: 4_999,
            waitOption: .twentyFourHours,
            now: now
        )

        XCTAssertEqual(item.title, "Linen shirt")
        XCTAssertEqual(item.priceMinorUnits, 4_999)
        XCTAssertEqual(item.currencyCode, "EUR")
        XCTAssertEqual(item.status, .waiting)
        XCTAssertEqual(item.waitOption, .twentyFourHours)
        XCTAssertEqual(item.readyAt, WaitOption.twentyFourHours.readyDate(from: now))
        XCTAssertEqual(try fetchItems(from: context).count, 1)
    }

    func testCreateItemRejectsEmptyTitle() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)

        XCTAssertThrowsError(
            try service.createItem(
                title: "   ",
                priceMinorUnits: nil,
                waitOption: .fiveDays
            )
        ) { error in
            XCTAssertEqual(error as? PurchaseItemServiceError, .emptyTitle)
        }
    }

    func testMarkBoughtAndNotBoughtSetDecisionState() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)
        let boughtDate = Date(timeIntervalSince1970: 20_000)
        let notBoughtDate = Date(timeIntervalSince1970: 30_000)

        let boughtItem = try service.createItem(title: "Bag", priceMinorUnits: 8_000, waitOption: .fiveDays)
        try service.markBought(boughtItem, decidedAt: boughtDate)

        XCTAssertEqual(boughtItem.status, .bought)
        XCTAssertEqual(boughtItem.decidedAt, boughtDate)

        let notBoughtItem = try service.createItem(title: "Lamp", priceMinorUnits: nil, waitOption: .sevenDays)
        try service.markNotBought(notBoughtItem, decidedAt: notBoughtDate)

        XCTAssertEqual(notBoughtItem.status, .notBought)
        XCTAssertEqual(notBoughtItem.decidedAt, notBoughtDate)
    }

    func testSummaryCountsStatusesAndSavedAmount() {
        let now = Date(timeIntervalSince1970: 40_000)
        let waiting = PurchaseItem(
            title: "Future",
            priceMinorUnits: 2_000,
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: now.addingTimeInterval(60)
        )
        let ready = PurchaseItem(
            title: "Expired",
            priceMinorUnits: 3_000,
            status: .waiting,
            waitOption: .twentyFourHours,
            readyAt: now.addingTimeInterval(-60)
        )
        let bought = PurchaseItem(
            title: "Bought",
            priceMinorUnits: 4_000,
            status: .bought,
            waitOption: .sevenDays,
            readyAt: now
        )
        let notBought = PurchaseItem(
            title: "Skipped",
            priceMinorUnits: 5_000,
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: now
        )
        let notBoughtWithoutPrice = PurchaseItem(
            title: "Skipped without price",
            priceMinorUnits: nil,
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: now
        )

        let summary = PurchaseItemService.summary(
            for: [waiting, ready, bought, notBought, notBoughtWithoutPrice],
            now: now
        )

        XCTAssertEqual(summary.waitingCount, 1)
        XCTAssertEqual(summary.readyCount, 1)
        XCTAssertEqual(summary.boughtCount, 1)
        XCTAssertEqual(summary.notBoughtCount, 2)
        XCTAssertEqual(summary.savedMinorUnits, 5_000)
    }

    func testNotificationIdentifierPersists() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)

        let item = try service.createItem(title: "Sneakers", priceMinorUnits: 12_000, waitOption: .fiveDays)
        item.notificationIdentifier = "notification-id"
        try context.save()

        let fetchedItem = try XCTUnwrap(fetchItems(from: context).first)
        XCTAssertEqual(fetchedItem.notificationIdentifier, "notification-id")
    }

    private func makeContext() throws -> ModelContext {
        let schema = Schema([PurchaseItem.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }

    private func fetchItems(from context: ModelContext) throws -> [PurchaseItem] {
        let descriptor = FetchDescriptor<PurchaseItem>(sortBy: [SortDescriptor(\.createdAt)])
        return try context.fetch(descriptor)
    }
}
