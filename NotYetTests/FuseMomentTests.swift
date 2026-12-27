import XCTest
@testable import NotYet

final class FuseMomentTests: XCTestCase {
    private let everyday = "You waited. That's the whole trick."
    private let newYear = "You waited. Happy New Year."

    func testNewYearMessageOnlyShowsAroundMidnight() throws {
        XCTAssertEqual(try message(2026, 12, 30, hour: 23), everyday)
        XCTAssertEqual(try message(2026, 12, 31, hour: 0), newYear)
        XCTAssertEqual(try message(2027, 1, 1, hour: 23), newYear)
        XCTAssertEqual(try message(2027, 1, 2, hour: 0), everyday)
        XCTAssertEqual(try message(2027, 7, 14, hour: 12), everyday)
    }

    func testMessageFollowsTheLocalTimeZone() throws {
        let date = try XCTUnwrap(calendar("UTC").date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 20)))

        XCTAssertEqual(FuseMoment.message(on: date, calendar: calendar("UTC")), everyday)
        XCTAssertEqual(FuseMoment.message(on: date, calendar: calendar("Asia/Tokyo")), newYear)
    }

    private func message(_ year: Int, _ month: Int, _ day: Int, hour: Int) throws -> String {
        let calendar = calendar("Europe/Paris")
        let components = DateComponents(year: year, month: month, day: day, hour: hour)
        return FuseMoment.message(on: try XCTUnwrap(calendar.date(from: components)), calendar: calendar)
    }

    private func calendar(_ timeZone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone)!
        return calendar
    }
}
