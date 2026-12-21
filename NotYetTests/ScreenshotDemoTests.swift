import XCTest
@testable import NotYet

final class ScreenshotDemoTests: XCTestCase {
    func testSampleItemsCoverEveryHomeAndLogState() {
        let now = Date()
        let items = ScreenshotDemo.sampleItems(now: now)

        let waiting = items.filter { $0.status == .waiting && $0.readyAt > now }
        let due = items.filter { $0.status == .waiting && $0.readyAt <= now }
        XCTAssertEqual(waiting.count, 4)
        XCTAssertEqual(due.count, 1)
        XCTAssertEqual(items.filter { $0.status == .notBought }.count, 3)
        XCTAssertEqual(items.filter { $0.status == .bought }.count, 1)
        XCTAssertTrue(items.contains { $0.id == ScreenshotDemo.headphonesID })
    }

    func testWaitingItemsReadyOnTheHour() {
        let now = Date()
        let calendar = Calendar.current
        for item in ScreenshotDemo.sampleItems(now: now) where item.status == .waiting {
            let parts = calendar.dateComponents([.minute, .second], from: item.readyAt)
            XCTAssertEqual(parts.minute, 0)
            XCTAssertEqual(parts.second, 0)
            XCTAssertEqual(item.createdAt, item.readyAt.addingTimeInterval(-item.waitOption.timeInterval))
        }
    }
}
