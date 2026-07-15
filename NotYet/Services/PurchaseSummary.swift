import Foundation

struct PurchaseSummary: Equatable {
    let waitingCount: Int
    let readyCount: Int
    let boughtCount: Int
    let notBoughtCount: Int
    let pendingMinorUnits: Int?
    let savedMinorUnits: Int?
    let pendingAmountsByCurrency: [String: Int]
    let savedAmountsByCurrency: [String: Int]
    let currencyCode: String

    var pendingUsesCurrencyConversion: Bool {
        containsForeignCurrency(in: pendingAmountsByCurrency)
    }

    var savedUsesCurrencyConversion: Bool {
        containsForeignCurrency(in: savedAmountsByCurrency)
    }

    var usesCurrencyConversion: Bool {
        pendingUsesCurrencyConversion || savedUsesCurrencyConversion
    }

    var hasUnavailableConversion: Bool {
        pendingMinorUnits == nil || savedMinorUnits == nil
    }

    private func containsForeignCurrency(in amounts: [String: Int]) -> Bool {
        amounts.contains { code, amount in
            amount != 0 && code.caseInsensitiveCompare(currencyCode) != .orderedSame
        }
    }
}
