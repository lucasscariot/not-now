import Foundation
import SwiftData

struct ReminderTime: Equatable {
    let hour: Int
    let minute: Int

    func scheduledDate(for baseDate: Date, calendar: Calendar = .current) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: baseDate)
        components.hour = hour
        components.minute = minute
        components.second = 0

        if let candidate = calendar.date(from: components), candidate >= baseDate {
            return candidate
        }

        let matchingComponents = DateComponents(hour: hour, minute: minute, second: 0)
        return calendar.nextDate(
            after: baseDate,
            matching: matchingComponents,
            matchingPolicy: .nextTime,
            direction: .forward
        ) ?? baseDate
    }

    func date(on date: Date = Date(), calendar: Calendar = .current) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components) ?? date
    }
}

enum PurchaseItemServiceError: LocalizedError, Equatable {
    case emptyTitle
    case negativePrice
    case invalidURL
    case itemAlreadyDecided

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Add a title before starting the wait."
        case .negativePrice:
            return "Price cannot be negative."
        case .invalidURL:
            return "Enter a valid product link."
        case .itemAlreadyDecided:
            return "Decided items cannot be edited."
        }
    }
}

@MainActor
final class PurchaseItemService {
    private let context: ModelContext
    private let defaultCurrencyCode = "EUR"

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func createItem(
        id: UUID = UUID(),
        title: String,
        priceMinorUnits: Int?,
        currencyCode: String = "EUR",
        waitOption: WaitOption,
        reminderTime: ReminderTime? = nil,
        note: String? = nil,
        productURLString: String? = nil,
        imageFileNames: [String] = [],
        motivationTags: [MotivationTag] = [],
        now: Date = Date()
    ) throws -> PurchaseItem {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw PurchaseItemServiceError.emptyTitle }
        if let priceMinorUnits, priceMinorUnits < 0 {
            throw PurchaseItemServiceError.negativePrice
        }
        let readyAt = reminderTime?.scheduledDate(for: waitOption.readyDate(from: now)) ?? waitOption.readyDate(from: now)

        let item = PurchaseItem(
            id: id,
            title: trimmedTitle,
            priceMinorUnits: priceMinorUnits,
            currencyCode: normalizedCurrencyCode(currencyCode),
            status: .waiting,
            waitOption: waitOption,
            createdAt: now,
            readyAt: readyAt,
            note: normalizedOptionalText(note),
            productURLString: try normalizedProductURLString(productURLString),
            imageFileNames: imageFileNames,
            motivationTags: motivationTags
        )

        context.insert(item)
        try context.save()
        return item
    }

    func updateItem(
        _ item: PurchaseItem,
        title: String,
        priceMinorUnits: Int?,
        currencyCode: String,
        waitOption: WaitOption,
        updatesWaitWindow: Bool,
        reminderTime: ReminderTime? = nil,
        note: String?,
        productURLString: String?,
        imageFileNames: [String],
        motivationTags: [MotivationTag],
        now: Date = Date()
    ) throws {
        guard !item.status.isDecided else { throw PurchaseItemServiceError.itemAlreadyDecided }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw PurchaseItemServiceError.emptyTitle }
        if let priceMinorUnits, priceMinorUnits < 0 {
            throw PurchaseItemServiceError.negativePrice
        }

        item.title = trimmedTitle
        item.priceMinorUnits = priceMinorUnits
        item.currencyCode = normalizedCurrencyCode(currencyCode)
        item.note = normalizedOptionalText(note)
        item.productURLString = try normalizedProductURLString(productURLString)
        item.imageFileNames = imageFileNames
        item.motivationTags = motivationTags

        if updatesWaitWindow {
            item.waitOption = waitOption
            item.readyAt = reminderTime?.scheduledDate(for: waitOption.readyDate(from: now)) ?? waitOption.readyDate(from: now)
            item.status = .waiting
            item.decidedAt = nil
        }

        try context.save()
    }

    func markBought(_ item: PurchaseItem, decidedAt: Date = Date()) throws {
        item.status = .bought
        item.decidedAt = decidedAt
        item.notificationIdentifier = nil
        try context.save()
    }

    func markNotBought(_ item: PurchaseItem, decidedAt: Date = Date()) throws {
        item.status = .notBought
        item.decidedAt = decidedAt
        item.notificationIdentifier = nil
        try context.save()
    }

    func delete(_ item: PurchaseItem) throws {
        context.delete(item)
        try context.save()
    }

    static func summary(
        for items: [PurchaseItem],
        now: Date = Date(),
        currencyCode: String = "EUR",
        exchangeRates: ExchangeRateTable? = nil
    ) -> PurchaseSummary {
        let waitingCount = items.filter { $0.status == .waiting && $0.readyAt > now }.count
        let readyCount = items.filter { $0.status == .readyForDecision || ($0.status == .waiting && $0.readyAt <= now) }.count
        let boughtCount = items.filter { $0.status == .bought }.count
        let notBoughtItems = items.filter { $0.status == .notBought }
        let normalizedCurrencyCode = currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pendingAmountsByCurrency = amountsByCurrency(for: items.filter { !$0.status.isDecided })
        let savedAmountsByCurrency = amountsByCurrency(for: notBoughtItems)
        let pendingMinorUnits = convertedTotal(
            pendingAmountsByCurrency,
            to: normalizedCurrencyCode,
            exchangeRates: exchangeRates
        )
        let savedMinorUnits = convertedTotal(
            savedAmountsByCurrency,
            to: normalizedCurrencyCode,
            exchangeRates: exchangeRates
        )

        return PurchaseSummary(
            waitingCount: waitingCount,
            readyCount: readyCount,
            boughtCount: boughtCount,
            notBoughtCount: notBoughtItems.count,
            pendingMinorUnits: pendingMinorUnits,
            savedMinorUnits: savedMinorUnits,
            pendingAmountsByCurrency: pendingAmountsByCurrency,
            savedAmountsByCurrency: savedAmountsByCurrency,
            currencyCode: normalizedCurrencyCode
        )
    }

    private static func amountsByCurrency(for items: [PurchaseItem]) -> [String: Int] {
        items.reduce(into: [:]) { totals, item in
            guard let priceMinorUnits = item.priceMinorUnits, priceMinorUnits != 0 else { return }
            let currencyCode = item.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            totals[currencyCode, default: 0] += priceMinorUnits
        }
    }

    private static func convertedTotal(
        _ amountsByCurrency: [String: Int],
        to targetCurrencyCode: String,
        exchangeRates: ExchangeRateTable?
    ) -> Int? {
        var convertedMinorUnits: Decimal = 0

        for (sourceCurrencyCode, sourceMinorUnits) in amountsByCurrency {
            let conversionRate: Decimal
            if sourceCurrencyCode == targetCurrencyCode {
                conversionRate = 1
            } else if let rate = exchangeRates?.conversionRate(
                from: sourceCurrencyCode,
                to: targetCurrencyCode
            ) {
                conversionRate = rate
            } else {
                return nil
            }

            convertedMinorUnits += Decimal(sourceMinorUnits) * conversionRate
        }

        var roundedMinorUnits = Decimal()
        NSDecimalRound(&roundedMinorUnits, &convertedMinorUnits, 0, .plain)
        return NSDecimalNumber(decimal: roundedMinorUnits).intValue
    }

    private func normalizedOptionalText(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    private func normalizedCurrencyCode(_ currencyCode: String) -> String {
        let trimmed = currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return trimmed.isEmpty ? defaultCurrencyCode : trimmed
    }

    private func normalizedProductURLString(_ value: String?) throws -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return nil }

        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil
        else {
            throw PurchaseItemServiceError.invalidURL
        }

        return url.absoluteString
    }
}
