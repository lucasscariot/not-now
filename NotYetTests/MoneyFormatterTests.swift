import XCTest
@testable import NotYet

final class MoneyFormatterTests: XCTestCase {
    private let formatter = MoneyFormatter()

    func testParsesWholeAndDecimalPricesIntoMinorUnits() {
        XCTAssertEqual(formatter.parseToMinorUnits("12"), 1_200)
        XCTAssertEqual(formatter.parseToMinorUnits("12.99"), 1_299)
        XCTAssertEqual(formatter.parseToMinorUnits("12,50"), 1_250)
        XCTAssertEqual(formatter.parseToMinorUnits("€ 3.40 EUR"), 340)
        XCTAssertEqual(formatter.parseToMinorUnits("£ 3.40 GBP"), 340)
        XCTAssertEqual(formatter.parseToMinorUnits("$ 3.40 USD"), 340)
    }

    func testRejectsInvalidAndNegativePrices() {
        XCTAssertNil(formatter.parseToMinorUnits("abc"))
        XCTAssertNil(formatter.parseToMinorUnits("-1"))
        XCTAssertNil(formatter.parseToMinorUnits("12.3.4"))
    }

    func testEmptyPriceIsValidAndContributesNoMinorUnits() {
        XCTAssertTrue(formatter.isValidPriceInput(""))
        XCTAssertNil(formatter.parseToMinorUnits(""))
    }

    func testFormatsPriceWithCurrency() {
        let formatted = formatter.format(minorUnits: 1_299, currencyCode: "EUR")

        XCTAssertTrue(formatted.contains("12"))
        XCTAssertTrue(formatted.contains("99"))
        XCTAssertTrue(formatted.contains("€") || formatted.localizedCaseInsensitiveContains("EUR"))
    }

    func testCreatesEditableInputString() {
        XCTAssertEqual(formatter.inputString(minorUnits: 1_299), "12.99")
        XCTAssertEqual(formatter.inputString(minorUnits: nil), "")
    }
}
