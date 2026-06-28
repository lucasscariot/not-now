import Foundation

struct MoneyFormatter {
    func format(minorUnits: Int?, currencyCode: String = "EUR") -> String {
        guard let minorUnits else { return "" }

        let number = NSDecimalNumber(value: Double(minorUnits) / 100)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2

        return formatter.string(from: number) ?? "\(currencyCode) \(number)"
    }

    func inputString(minorUnits: Int?) -> String {
        guard let minorUnits else { return "" }
        return String(format: "%.2f", Double(minorUnits) / 100)
    }

    func currencyDisplay(currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode

        if let symbol = formatter.currencySymbol, !symbol.isEmpty, symbol != currencyCode {
            return "\(symbol) \(currencyCode)"
        }

        return currencyCode
    }

    func parseToMinorUnits(_ input: String) -> Int? {
        let cleanedInput = input
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "£", with: "")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: "EUR", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "GBP", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "USD", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")

        guard !cleanedInput.isEmpty else { return nil }
        guard !cleanedInput.hasPrefix("-") else { return nil }
        guard cleanedInput.filter({ $0 == "." }).count <= 1 else { return nil }
        guard let decimal = Decimal(string: cleanedInput, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        guard decimal >= 0 else { return nil }

        var amount = decimal
        var multiplier = Decimal(100)
        var cents = Decimal()
        NSDecimalMultiply(&cents, &amount, &multiplier, .plain)

        var rounded = Decimal()
        NSDecimalRound(&rounded, &cents, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    func isValidPriceInput(_ input: String) -> Bool {
        input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || parseToMinorUnits(input) != nil
    }
}
