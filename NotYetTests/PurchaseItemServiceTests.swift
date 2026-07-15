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
            currencyCode: "gbp",
            waitOption: .twentyFourHours,
            note: "  Looks useful  ",
            productURLString: "example.com/shirt",
            imageFileNames: ["image-one.img"],
            motivationTags: [.discount, .replacement],
            now: now
        )

        XCTAssertEqual(item.title, "Linen shirt")
        XCTAssertEqual(item.priceMinorUnits, 4_999)
        XCTAssertEqual(item.currencyCode, "GBP")
        XCTAssertEqual(item.status, .waiting)
        XCTAssertEqual(item.waitOption, .twentyFourHours)
        XCTAssertEqual(item.readyAt, WaitOption.twentyFourHours.readyDate(from: now))
        XCTAssertEqual(item.note, "Looks useful")
        XCTAssertEqual(item.productURLString, "https://example.com/shirt")
        XCTAssertEqual(item.imageFileNames, ["image-one.img"])
        XCTAssertEqual(item.motivationTags, [.discount, .replacement])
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

    func testEarlyNotBoughtDecisionKeepsItemInHistoryAndSavedSummary() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)
        let now = Date(timeIntervalSince1970: 40_000)
        let decidedAt = Date(timeIntervalSince1970: 41_000)

        let item = try service.createItem(
            title: "Headphones",
            priceMinorUnits: 12_500,
            waitOption: .sevenDays,
            now: now
        )
        item.notificationIdentifier = "pending-reminder"
        try context.save()

        try service.markNotBought(item, decidedAt: decidedAt)

        let items = try fetchItems(from: context)
        let summary = PurchaseItemService.summary(for: items, now: now, currencyCode: "EUR")

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(item.status, .notBought)
        XCTAssertEqual(item.decidedAt, decidedAt)
        XCTAssertNil(item.notificationIdentifier)
        XCTAssertEqual(summary.waitingCount, 0)
        XCTAssertEqual(summary.notBoughtCount, 1)
        XCTAssertEqual(summary.savedMinorUnits, 12_500)
    }

    func testCreateItemAppliesReminderTimeAfterWaitWindow() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 17, minute: 30))!
        let reminderTime = ReminderTime(hour: 9, minute: 0)

        let item = try service.createItem(
            title: "Desk lamp",
            priceMinorUnits: nil,
            waitOption: .twentyFourHours,
            reminderTime: reminderTime,
            now: now
        )

        XCTAssertEqual(
            item.readyAt,
            calendar.date(from: DateComponents(year: 2026, month: 1, day: 3, hour: 9, minute: 0))
        )
    }

    func testCreateItemRejectsInvalidProductURL() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)

        XCTAssertThrowsError(
            try service.createItem(
                title: "Lamp",
                priceMinorUnits: nil,
                waitOption: .fiveDays,
                productURLString: "not a url"
            )
        ) { error in
            XCTAssertEqual(error as? PurchaseItemServiceError, .invalidURL)
        }
    }

    func testUpdateItemEditsMetadataAndCanRestartWaitWindow() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)
        let now = Date(timeIntervalSince1970: 60_000)
        let item = try service.createItem(title: "Bag", priceMinorUnits: 8_000, waitOption: .fiveDays, now: now)

        try service.updateItem(
            item,
            title: "  Better bag  ",
            priceMinorUnits: 7_500,
            currencyCode: "USD",
            waitOption: .sevenDays,
            updatesWaitWindow: true,
            note: "  Check material  ",
            productURLString: "https://example.com/bag",
            imageFileNames: ["bag.img"],
            motivationTags: [.excited, .workNeed],
            now: now
        )

        XCTAssertEqual(item.title, "Better bag")
        XCTAssertEqual(item.priceMinorUnits, 7_500)
        XCTAssertEqual(item.currencyCode, "USD")
        XCTAssertEqual(item.waitOption, .sevenDays)
        XCTAssertEqual(item.readyAt, WaitOption.sevenDays.readyDate(from: now))
        XCTAssertEqual(item.status, .waiting)
        XCTAssertEqual(item.note, "Check material")
        XCTAssertEqual(item.productURLString, "https://example.com/bag")
        XCTAssertEqual(item.imageFileNames, ["bag.img"])
        XCTAssertEqual(item.motivationTags, [.excited, .workNeed])
    }

    func testUpdateItemRejectsDecidedItems() throws {
        let context = try makeContext()
        let service = PurchaseItemService(context: context)
        let item = try service.createItem(title: "Bag", priceMinorUnits: nil, waitOption: .fiveDays)
        try service.markBought(item)

        XCTAssertThrowsError(
            try service.updateItem(
                item,
                title: "Bag",
                priceMinorUnits: nil,
                currencyCode: "EUR",
                waitOption: .fiveDays,
                updatesWaitWindow: false,
                note: nil,
                productURLString: nil,
                imageFileNames: [],
                motivationTags: []
            )
        ) { error in
            XCTAssertEqual(error as? PurchaseItemServiceError, .itemAlreadyDecided)
        }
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
            now: now,
            currencyCode: "EUR"
        )

        XCTAssertEqual(summary.waitingCount, 1)
        XCTAssertEqual(summary.readyCount, 1)
        XCTAssertEqual(summary.boughtCount, 1)
        XCTAssertEqual(summary.notBoughtCount, 2)
        XCTAssertEqual(summary.pendingMinorUnits, 5_000)
        XCTAssertEqual(summary.savedMinorUnits, 5_000)
    }

    func testSummaryConvertsBudgetAmountsToMainCurrency() {
        let now = Date(timeIntervalSince1970: 40_000)
        let pendingEUR = PurchaseItem(
            title: "Pending EUR",
            priceMinorUnits: 6_000,
            currencyCode: "EUR",
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: now
        )
        let pendingGBP = PurchaseItem(
            title: "Pending GBP",
            priceMinorUnits: 9_000,
            currencyCode: "GBP",
            status: .readyForDecision,
            waitOption: .fiveDays,
            readyAt: now
        )
        let savedEUR = PurchaseItem(
            title: "Skipped EUR",
            priceMinorUnits: 5_000,
            currencyCode: "EUR",
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: now
        )
        let savedGBP = PurchaseItem(
            title: "Skipped GBP",
            priceMinorUnits: 7_000,
            currencyCode: "GBP",
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: now
        )

        let exchangeRates = ExchangeRateTable(
            ratesPerEuro: ["GBP": Decimal(string: "0.85215")!],
            effectiveDate: now,
            fetchedAt: now
        )
        let summary = PurchaseItemService.summary(
            for: [pendingEUR, pendingGBP, savedEUR, savedGBP],
            now: now,
            currencyCode: "GBP",
            exchangeRates: exchangeRates
        )

        XCTAssertEqual(summary.notBoughtCount, 2)
        XCTAssertEqual(summary.pendingMinorUnits, 14_113)
        XCTAssertEqual(summary.savedMinorUnits, 11_261)
        XCTAssertEqual(summary.pendingAmountsByCurrency, ["EUR": 6_000, "GBP": 9_000])
        XCTAssertEqual(summary.savedAmountsByCurrency, ["EUR": 5_000, "GBP": 7_000])
        XCTAssertEqual(summary.currencyCode, "GBP")
    }

    func testSummaryReturnsNativeTotalsWhenAConversionRateIsUnavailable() {
        let now = Date(timeIntervalSince1970: 40_000)
        let pendingEUR = PurchaseItem(
            title: "Pending EUR",
            priceMinorUnits: 6_000,
            currencyCode: "EUR",
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: now.addingTimeInterval(60)
        )
        let pendingGBP = PurchaseItem(
            title: "Pending GBP",
            priceMinorUnits: 9_000,
            currencyCode: "GBP",
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: now.addingTimeInterval(60)
        )

        let summary = PurchaseItemService.summary(
            for: [pendingEUR, pendingGBP],
            now: now,
            currencyCode: "GBP"
        )

        XCTAssertNil(summary.pendingMinorUnits)
        XCTAssertEqual(summary.pendingAmountsByCurrency, ["EUR": 6_000, "GBP": 9_000])
        XCTAssertTrue(summary.hasUnavailableConversion)
    }

    func testNotBoughtFeedbackIncludesItemAndTotalSavedAmounts() {
        let formatter = MoneyFormatter()
        let earlierItem = PurchaseItem(
            title: "Earlier skip",
            priceMinorUnits: 1_000,
            currencyCode: "EUR",
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: Date()
        )
        let currentItem = PurchaseItem(
            title: "Current skip",
            priceMinorUnits: 2_500,
            currencyCode: "EUR",
            status: .notBought,
            waitOption: .fiveDays,
            readyAt: Date()
        )

        let feedback = DecisionFeedback.notBought(
            item: currentItem,
            items: [earlierItem, currentItem]
        )

        XCTAssertEqual(feedback.kind, .notBought)
        XCTAssertEqual(
            feedback.title,
            "\(formatter.format(minorUnits: 2_500, currencyCode: "EUR")) stayed with you"
        )
        XCTAssertEqual(
            feedback.message,
            "\(formatter.format(minorUnits: 3_500, currencyCode: "EUR")) saved in total."
        )
    }

    func testBoughtFeedbackUsesNeutralCopyAndUniquePresentationID() {
        let firstFeedback = DecisionFeedback.bought()
        let secondFeedback = DecisionFeedback.bought()

        XCTAssertEqual(firstFeedback.kind, .bought)
        XCTAssertEqual(firstFeedback.title, "Decision logged")
        XCTAssertTrue(firstFeedback.message.contains("No judgment"))
        XCTAssertNotEqual(firstFeedback.id, secondFeedback.id)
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

    func testMetadataArraysDefaultToEmptyWhenRawStorageIsNil() {
        let item = PurchaseItem(
            title: "Existing item",
            priceMinorUnits: nil,
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: Date()
        )

        item.imageFileNamesRawValue = nil
        item.motivationTagsRawValue = nil

        XCTAssertEqual(item.imageFileNames, [])
        XCTAssertEqual(item.motivationTags, [])

        item.imageFileNames = ["existing.img"]
        item.motivationTags = [.gift]

        XCTAssertEqual(item.imageFileNames, ["existing.img"])
        XCTAssertEqual(item.motivationTags, [.gift])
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
