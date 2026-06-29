import XCTest
@testable import NotYet

final class WaitOptionTests: XCTestCase {
    func testReadyDateUsesConfiguredDuration() {
        let now = Date(timeIntervalSince1970: 0)

        XCTAssertEqual(
            WaitOption.twentyFourHours.readyDate(from: now),
            Date(timeIntervalSince1970: 24 * 60 * 60)
        )
        XCTAssertEqual(
            WaitOption.fiveDays.readyDate(from: now),
            Date(timeIntervalSince1970: 5 * 24 * 60 * 60)
        )
        XCTAssertEqual(
            WaitOption.sevenDays.readyDate(from: now),
            Date(timeIntervalSince1970: 7 * 24 * 60 * 60)
        )
        XCTAssertEqual(
            WaitOption.fourteenDays.readyDate(from: now),
            Date(timeIntervalSince1970: 14 * 24 * 60 * 60)
        )
        XCTAssertEqual(
            WaitOption.thirtyDays.readyDate(from: now),
            Date(timeIntervalSince1970: 30 * 24 * 60 * 60)
        )
    }

    func testPreferredWaitOptionsParseValidUniqueOptionsInCanonicalOrder() {
        let rawValues = [
            WaitOption.thirtyDays.rawValue,
            "unknown",
            WaitOption.fiveDays.rawValue,
            WaitOption.fiveDays.rawValue
        ].joined(separator: ",")

        XCTAssertEqual(
            AppPreferences.waitOptions(from: rawValues),
            [.fiveDays, .thirtyDays]
        )
    }

    func testPreferredWaitOptionsFallbackWhenStoredValueIsInvalid() {
        XCTAssertEqual(AppPreferences.waitOptions(from: "unknown"), WaitOption.allCases)
    }

    func testPreferredWaitOptionRawValueNormalizesSelection() {
        XCTAssertEqual(
            AppPreferences.rawValue(for: [.thirtyDays, .fiveDays, .fiveDays]),
            [
                WaitOption.fiveDays.rawValue,
                WaitOption.thirtyDays.rawValue
            ].joined(separator: ",")
        )

        XCTAssertEqual(
            AppPreferences.rawValue(for: []),
            AppPreferences.defaultPreferredWaitOptionRawValues
        )
    }
}
