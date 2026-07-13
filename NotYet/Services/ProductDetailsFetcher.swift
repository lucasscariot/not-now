import Foundation

struct ProductDetails: Equatable, Sendable {
    let title: String?
    let priceMinorUnits: Int?
    let currencyCode: String?

    var isEmpty: Bool {
        title == nil && priceMinorUnits == nil
    }
}

enum ProductDetailsFetchError: LocalizedError, Equatable {
    case invalidURL
    case couldNotLoadPage
    case noDetailsFound

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid product link."
        case .couldNotLoadPage:
            return "We couldn't load this page. Check the link and try again."
        case .noDetailsFound:
            return "We couldn't find a name or price on this page. Add them manually."
        }
    }
}

struct ProductDetailsFetcher {
    private static let maximumResponseBytes = 2_000_000

    private let session: URLSession
    private let parser: ProductDetailsParser

    init(session: URLSession = .shared, parser: ProductDetailsParser = ProductDetailsParser()) {
        self.session = session
        self.parser = parser
    }

    func fetch(from input: String) async throws -> ProductDetails {
        guard let url = Self.normalizedURL(from: input) else {
            throw ProductDetailsFetchError.invalidURL
        }

        var request = URLRequest(url: url, timeoutInterval: 7)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ProductDetailsFetchError.couldNotLoadPage
        }

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode)
        else {
            throw ProductDetailsFetchError.couldNotLoadPage
        }

        let limitedData = Data(data.prefix(Self.maximumResponseBytes))
        guard let html = String(data: limitedData, encoding: .utf8)
                ?? String(data: limitedData, encoding: .isoLatin1)
        else {
            throw ProductDetailsFetchError.couldNotLoadPage
        }

        let details = parser.parse(html: html)
        guard !details.isEmpty else {
            throw ProductDetailsFetchError.noDetailsFound
        }

        return details
    }

    static func normalizedURL(from input: String) -> URL? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil
        else {
            return nil
        }

        return url
    }
}

struct ProductDetailsParser {
    func parse(html: String) -> ProductDetails {
        let structuredDetails = structuredProductDetails(in: html)
        let metadata = metadataValues(in: html)

        let metadataTitle = firstValue(
            for: ["og:title", "twitter:title", "name"],
            in: metadata
        ) ?? firstCapture(pattern: #"<title\b[^>]*>(.*?)</title>"#, in: html)

        let metadataPrice = firstValue(
            for: ["product:price:amount", "og:price:amount", "price"],
            in: metadata
        ) ?? itemPropertyValue(named: "price", in: html)

        let metadataCurrency = firstValue(
            for: ["product:price:currency", "og:price:currency", "pricecurrency"],
            in: metadata
        ) ?? itemPropertyValue(named: "priceCurrency", in: html)

        let title = structuredDetails.title ?? normalizedText(metadataTitle)
        let priceMinorUnits = structuredDetails.priceMinorUnits ?? minorUnits(from: metadataPrice)
        let currencyCode = structuredDetails.currencyCode
            ?? normalizedCurrencyCode(metadataCurrency, priceText: metadataPrice)

        return ProductDetails(
            title: title,
            priceMinorUnits: priceMinorUnits,
            currencyCode: currencyCode
        )
    }

    private func structuredProductDetails(in html: String) -> ProductDetails {
        let scriptPattern = #"<script\b[^>]*type\s*=\s*[\"']application/ld\+json[\"'][^>]*>(.*?)</script>"#
        let scripts = captures(pattern: scriptPattern, in: html)
        var title: String?
        var priceMinorUnits: Int?
        var currencyCode: String?

        for script in scripts {
            let cleanedScript = script
                .replacingOccurrences(of: "<!--", with: "")
                .replacingOccurrences(of: "-->", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            guard let data = cleanedScript.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data)
            else {
                continue
            }

            let product = firstObject(ofType: ["product", "productgroup"], in: object)
            if title == nil {
                title = normalizedText(product?["name"] as? String)
            }

            let offers: Any?
            if let productOffers = product?["offers"] {
                offers = productOffers
            } else {
                offers = firstObject(ofType: ["offer", "aggregateoffer"], in: object)
            }
            let offerDetails = priceDetails(from: offers)
            if priceMinorUnits == nil {
                priceMinorUnits = offerDetails.priceMinorUnits
            }
            if currencyCode == nil {
                currencyCode = offerDetails.currencyCode
            }

            if title != nil && priceMinorUnits != nil {
                break
            }
        }

        return ProductDetails(
            title: title,
            priceMinorUnits: priceMinorUnits,
            currencyCode: currencyCode
        )
    }

    private func firstObject(ofType types: Set<String>, in object: Any) -> [String: Any]? {
        if let dictionary = object as? [String: Any] {
            let objectTypes: [String]
            if let type = dictionary["@type"] as? String {
                objectTypes = [type]
            } else {
                objectTypes = dictionary["@type"] as? [String] ?? []
            }

            if objectTypes.contains(where: { types.contains($0.lowercased()) }) {
                return dictionary
            }

            for value in dictionary.values {
                if let match = firstObject(ofType: types, in: value) {
                    return match
                }
            }
        } else if let array = object as? [Any] {
            for value in array {
                if let match = firstObject(ofType: types, in: value) {
                    return match
                }
            }
        }

        return nil
    }

    private func priceDetails(from object: Any?) -> (priceMinorUnits: Int?, currencyCode: String?) {
        guard let object else { return (nil, nil) }

        if let offers = object as? [Any] {
            for offer in offers {
                let details = priceDetails(from: offer)
                if details.priceMinorUnits != nil {
                    return details
                }
            }
            return (nil, nil)
        }

        guard let offer = object as? [String: Any] else {
            return (minorUnits(from: object), nil)
        }

        let priceValue = offer["price"] ?? offer["lowPrice"]
        var priceMinorUnits = minorUnits(from: priceValue)
        var currencyCode = normalizedCurrencyCode(offer["priceCurrency"] as? String, priceText: nil)

        if priceMinorUnits == nil, let specification = offer["priceSpecification"] {
            let nestedDetails = priceDetails(from: specification)
            priceMinorUnits = nestedDetails.priceMinorUnits
            currencyCode = currencyCode ?? nestedDetails.currencyCode
        }

        return (priceMinorUnits, currencyCode)
    }

    private func metadataValues(in html: String) -> [String: String] {
        let tags = captures(pattern: #"(<meta\b[^>]*>)"#, in: html)
        var values: [String: String] = [:]

        for tag in tags {
            let attributes = attributes(in: tag)
            guard let key = attributes["property"] ?? attributes["name"] ?? attributes["itemprop"],
                  let content = attributes["content"],
                  values[key.lowercased()] == nil
            else {
                continue
            }

            values[key.lowercased()] = decodeHTMLEntities(content)
        }

        return values
    }

    private func attributes(in tag: String) -> [String: String] {
        let pattern = #"([A-Za-z_:][-A-Za-z0-9_:.]*)\s*=\s*(?:\"([^\"]*)\"|'([^']*)'|([^\s\"'=<>`]+))"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [:] }

        let range = NSRange(tag.startIndex..., in: tag)
        var attributes: [String: String] = [:]

        for match in regex.matches(in: tag, range: range) {
            guard let keyRange = Range(match.range(at: 1), in: tag) else { continue }
            let key = String(tag[keyRange]).lowercased()

            for captureIndex in 2...4 {
                guard match.range(at: captureIndex).location != NSNotFound,
                      let valueRange = Range(match.range(at: captureIndex), in: tag)
                else {
                    continue
                }
                attributes[key] = String(tag[valueRange])
                break
            }
        }

        return attributes
    }

    private func itemPropertyValue(named name: String, in html: String) -> String? {
        let escapedName = NSRegularExpression.escapedPattern(for: name)
        let tagPattern = #"(<[^>]*\bitemprop\s*=\s*[\"']"# + escapedName + #"[\"'][^>]*>)"#

        for tag in captures(pattern: tagPattern, in: html) {
            if let content = attributes(in: tag)["content"] {
                return decodeHTMLEntities(content)
            }
        }

        let textPattern = #"<[^>]*\bitemprop\s*=\s*[\"']"# + escapedName + #"[\"'][^>]*>([^<]+)<"#
        return firstCapture(pattern: textPattern, in: html)
    }

    private func firstValue(for keys: [String], in values: [String: String]) -> String? {
        for key in keys {
            if let value = values[key] {
                return value
            }
        }
        return nil
    }

    private func minorUnits(from value: Any?) -> Int? {
        let rawValue: String
        if let number = value as? NSNumber {
            rawValue = number.stringValue
        } else if let string = value as? String {
            rawValue = string
        } else {
            return nil
        }

        var numeric = rawValue.filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
        guard !numeric.isEmpty, !numeric.hasPrefix("-") else { return nil }

        let dotIndexes = numeric.indices.filter { numeric[$0] == "." }
        let commaIndexes = numeric.indices.filter { numeric[$0] == "," }

        if let lastDot = dotIndexes.last, let lastComma = commaIndexes.last {
            if lastDot > lastComma {
                numeric = numeric.replacingOccurrences(of: ",", with: "")
            } else {
                numeric = numeric.replacingOccurrences(of: ".", with: "")
                numeric = numeric.replacingOccurrences(of: ",", with: ".")
            }
        } else if !commaIndexes.isEmpty {
            numeric = normalizedSingleSeparatorPrice(numeric, separator: ",")
        } else if dotIndexes.count > 1 {
            numeric = normalizedSingleSeparatorPrice(numeric, separator: ".")
        } else if dotIndexes.count == 1, hasThousandsSuffix(numeric, separator: ".") {
            numeric = numeric.replacingOccurrences(of: ".", with: "")
        }

        guard let decimal = Decimal(string: numeric, locale: Locale(identifier: "en_US_POSIX")),
              decimal >= 0
        else {
            return nil
        }

        var amount = decimal
        var multiplier = Decimal(100)
        var cents = Decimal()
        NSDecimalMultiply(&cents, &amount, &multiplier, .plain)

        var rounded = Decimal()
        NSDecimalRound(&rounded, &cents, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    private func normalizedSingleSeparatorPrice(_ value: String, separator: Character) -> String {
        let parts = value.split(separator: separator, omittingEmptySubsequences: false)
        guard parts.count > 1 else { return value }

        if parts.count == 2 {
            if parts[1].count == 3 {
                return parts.joined()
            }
            return parts.joined(separator: ".")
        }

        if let last = parts.last, last.count == 2 {
            return parts.dropLast().joined() + "." + last
        }

        return parts.joined()
    }

    private func hasThousandsSuffix(_ value: String, separator: Character) -> Bool {
        guard let separatorIndex = value.firstIndex(of: separator) else { return false }
        return value.distance(from: value.index(after: separatorIndex), to: value.endIndex) == 3
    }

    private func normalizedCurrencyCode(_ value: String?, priceText: String?) -> String? {
        let combined = [value, priceText].compactMap { $0 }.joined(separator: " ")
        let uppercased = combined.uppercased()

        for code in ["EUR", "GBP", "USD"] where uppercased.contains(code) {
            return code
        }

        if combined.contains("€") { return "EUR" }
        if combined.contains("£") { return "GBP" }
        if combined.contains("$") { return "USD" }

        let explicitCode = value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        if let explicitCode, explicitCode.count == 3,
           explicitCode.allSatisfy({ $0.isLetter }) {
            return explicitCode
        }

        return nil
    }

    private func normalizedText(_ value: String?) -> String? {
        guard let value else { return nil }
        let decoded = decodeHTMLEntities(value)
        let withoutTags = decoded.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: " ",
            options: .regularExpression
        )
        let normalized = withoutTags
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return normalized.isEmpty ? nil : normalized
    }

    private func decodeHTMLEntities(_ value: String) -> String {
        var decoded = value
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")

        guard let regex = try? NSRegularExpression(pattern: #"&#(x?[0-9A-Fa-f]+);"#) else {
            return decoded
        }

        let matches = regex.matches(in: decoded, range: NSRange(decoded.startIndex..., in: decoded))
        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: decoded),
                  let valueRange = Range(match.range(at: 1), in: decoded)
            else {
                continue
            }

            let encodedValue = String(decoded[valueRange])
            let radix = encodedValue.hasPrefix("x") ? 16 : 10
            let digits = encodedValue.hasPrefix("x") ? String(encodedValue.dropFirst()) : encodedValue
            guard let scalarValue = UInt32(digits, radix: radix),
                  let scalar = UnicodeScalar(scalarValue)
            else {
                continue
            }

            decoded.replaceSubrange(fullRange, with: String(Character(scalar)))
        }

        return decoded
    }

    private func captures(pattern: String, in value: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else {
            return []
        }

        let range = NSRange(value.startIndex..., in: value)
        return regex.matches(in: value, range: range).compactMap { match in
            guard match.numberOfRanges > 1,
                  let captureRange = Range(match.range(at: 1), in: value)
            else {
                return nil
            }
            return String(value[captureRange])
        }
    }

    private func firstCapture(pattern: String, in value: String) -> String? {
        captures(pattern: pattern, in: value).first.map(decodeHTMLEntities)
    }
}
