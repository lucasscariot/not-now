import XCTest
@testable import NotYet

final class ExchangeRateServiceTests: XCTestCase {
    func testParsesECBReferenceRatesAndConvertsAcrossCurrencies() throws {
        let fetchedAt = Date(timeIntervalSince1970: 1_000)
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <Envelope>
            <Cube>
                <Cube time="2026-07-14">
                    <Cube currency="USD" rate="1.1405"/>
                    <Cube currency="GBP" rate="0.85215"/>
                </Cube>
            </Cube>
        </Envelope>
        """

        let table = try ExchangeRateService.parseECBResponse(Data(xml.utf8), fetchedAt: fetchedAt)

        XCTAssertEqual(table.fetchedAt, fetchedAt)
        XCTAssertEqual(table.ratesPerEuro["GBP"], Decimal(string: "0.85215"))
        XCTAssertEqual(table.conversionRate(from: "EUR", to: "GBP"), Decimal(string: "0.85215"))
        XCTAssertEqual(
            table.conversionRate(from: "USD", to: "GBP"),
            Decimal(string: "0.85215")! / Decimal(string: "1.1405")!
        )
    }

    func testPersistsAndReadsCachedRates() throws {
        let suiteName = "ExchangeRateServiceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let table = ExchangeRateTable(
            ratesPerEuro: ["GBP": Decimal(string: "0.85")!],
            effectiveDate: Date(timeIntervalSince1970: 2_000),
            fetchedAt: Date(timeIntervalSince1970: 3_000)
        )
        let service = ExchangeRateService(defaults: defaults)

        service.cache(table)

        XCTAssertEqual(service.cachedTable(), table)
    }
}
