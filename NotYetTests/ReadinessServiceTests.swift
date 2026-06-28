import SwiftData
import XCTest
@testable import NotYet

@MainActor
final class ReadinessServiceTests: XCTestCase {
    func testExpiredWaitingItemsBecomeReadyForDecision() throws {
        let context = try makeContext()
        let now = Date(timeIntervalSince1970: 50_000)
        let expired = PurchaseItem(
            title: "Expired",
            priceMinorUnits: nil,
            status: .waiting,
            waitOption: .twentyFourHours,
            readyAt: now.addingTimeInterval(-1)
        )
        let future = PurchaseItem(
            title: "Future",
            priceMinorUnits: nil,
            status: .waiting,
            waitOption: .fiveDays,
            readyAt: now.addingTimeInterval(1_000)
        )

        context.insert(expired)
        context.insert(future)
        try context.save()

        let updatedCount = try ReadinessService(context: context).updateReadiness(
            for: [expired, future],
            now: now
        )

        XCTAssertEqual(updatedCount, 1)
        XCTAssertEqual(expired.status, .readyForDecision)
        XCTAssertEqual(future.status, .waiting)
    }

    private func makeContext() throws -> ModelContext {
        let schema = Schema([PurchaseItem.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }
}
