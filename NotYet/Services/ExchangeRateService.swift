import Foundation

struct ExchangeRateTable: Codable, Equatable {
    static let baseCurrencyCode = "EUR"

    let ratesPerEuro: [String: Decimal]
    let effectiveDate: Date
    let fetchedAt: Date

    func conversionRate(from sourceCurrencyCode: String, to targetCurrencyCode: String) -> Decimal? {
        let source = Self.normalizedCurrencyCode(sourceCurrencyCode)
        let target = Self.normalizedCurrencyCode(targetCurrencyCode)

        if source == target {
            return 1
        }

        guard let sourceRate = ratePerEuro(for: source),
              let targetRate = ratePerEuro(for: target),
              sourceRate != 0
        else {
            return nil
        }

        return targetRate / sourceRate
    }

    private func ratePerEuro(for currencyCode: String) -> Decimal? {
        currencyCode == Self.baseCurrencyCode ? 1 : ratesPerEuro[currencyCode]
    }

    private static func normalizedCurrencyCode(_ currencyCode: String) -> String {
        currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}

enum ExchangeRateServiceError: Error, Equatable {
    case invalidResponse
    case invalidData
}

struct ExchangeRateService {
    static let endpoint = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!
    static let cacheLifetime: TimeInterval = 12 * 60 * 60

    private static let cacheKey = "ecbExchangeRateTable"

    private let session: URLSession
    private let defaults: UserDefaults
    private let now: () -> Date

    init(
        session: URLSession = .shared,
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.session = session
        self.defaults = defaults
        self.now = now
    }

    func loadLatest() async -> ExchangeRateTable? {
        let cachedTable = cachedTable()
        if let cachedTable,
           now().timeIntervalSince(cachedTable.fetchedAt) < Self.cacheLifetime {
            return cachedTable
        }

        do {
            let table = try await fetchLatest()
            cache(table)
            return table
        } catch {
            return cachedTable
        }
    }

    func cachedTable() -> ExchangeRateTable? {
        guard let data = defaults.data(forKey: Self.cacheKey) else { return nil }
        return try? JSONDecoder().decode(ExchangeRateTable.self, from: data)
    }

    func cache(_ table: ExchangeRateTable) {
        guard let data = try? JSONEncoder().encode(table) else { return }
        defaults.set(data, forKey: Self.cacheKey)
    }

    func fetchLatest() async throws -> ExchangeRateTable {
        let (data, response) = try await session.data(from: Self.endpoint)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode)
        else {
            throw ExchangeRateServiceError.invalidResponse
        }

        return try Self.parseECBResponse(data, fetchedAt: now())
    }

    static func parseECBResponse(_ data: Data, fetchedAt: Date) throws -> ExchangeRateTable {
        let delegate = ECBExchangeRateParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate

        guard parser.parse(),
              let effectiveDate = delegate.effectiveDate,
              !delegate.ratesPerEuro.isEmpty
        else {
            throw ExchangeRateServiceError.invalidData
        }

        return ExchangeRateTable(
            ratesPerEuro: delegate.ratesPerEuro,
            effectiveDate: effectiveDate,
            fetchedAt: fetchedAt
        )
    }
}

private final class ECBExchangeRateParserDelegate: NSObject, XMLParserDelegate {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var effectiveDate: Date?
    var ratesPerEuro: [String: Decimal] = [:]

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        if let dateString = attributeDict["time"] {
            effectiveDate = Self.dateFormatter.date(from: dateString)
        }

        guard let currencyCode = attributeDict["currency"]?.uppercased(),
              let rateString = attributeDict["rate"],
              let rate = Decimal(string: rateString, locale: Locale(identifier: "en_US_POSIX"))
        else {
            return
        }

        ratesPerEuro[currencyCode] = rate
    }
}
