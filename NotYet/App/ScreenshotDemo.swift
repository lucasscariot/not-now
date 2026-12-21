#if DEBUG
import Foundation
import SwiftData

/// Debug-only demo mode for App Store screenshots.
///
/// Launch with `-NotYetDemo YES` to run against an in-memory store seeded with
/// sample purchases. Optional arguments:
/// - `-NotYetDemoTab allItems` opens the All Items tab.
/// - `-NotYetDemoDetail YES` opens the headphones item detail.
/// - `-NotYetDemoNewPurchase YES` opens the new purchase sheet.
enum ScreenshotDemo {
    static let headphonesID = UUID(uuidString: "6E0F3D2A-1B6C-4E58-9C3A-0D5B7A1E4F21")!

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: "NotYetDemo") }
    static var opensAllItems: Bool { UserDefaults.standard.string(forKey: "NotYetDemoTab") == "allItems" }
    static var opensDetail: Bool { isEnabled && UserDefaults.standard.bool(forKey: "NotYetDemoDetail") }
    static var opensNewPurchase: Bool { isEnabled && UserDefaults.standard.bool(forKey: "NotYetDemoNewPurchase") }

    static func makeContainer() throws -> ModelContainer {
        let container = try ModelContainer(
            for: PurchaseItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        for item in sampleItems(now: Date()) {
            context.insert(item)
        }
        try context.save()

        applyDemoPreferences(to: .standard)
        return container
    }

    /// Overrides demo preferences in the volatile argument domain so they win
    /// over saved values without ever being written to the persistent store.
    static func applyDemoPreferences(to defaults: UserDefaults) {
        let domainName = UserDefaults.argumentDomain
        var overrides = defaults.volatileDomain(forName: domainName)
        overrides[AppPreferences.hasCompletedFirstCaptureKey] = true
        overrides[AppPreferences.defaultCurrencyCodeKey] = "EUR"
        defaults.setVolatileDomain(overrides, forName: domainName)
    }

    static func sampleItems(now: Date) -> [PurchaseItem] {
        let hour: TimeInterval = 60 * 60
        let day: TimeInterval = 24 * hour

        func waiting(
            id: UUID = UUID(),
            _ title: String,
            _ euros: Int,
            _ option: WaitOption,
            days: Int,
            at hourOfDay: Int,
            note: String? = nil,
            url: String? = nil,
            tags: [MotivationTag] = []
        ) -> PurchaseItem {
            // Pin ready times to a clean time of day so dates read well in screenshots.
            let calendar = Calendar.current
            let readyDay = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)) ?? now
            let readyAt = calendar.date(bySettingHour: hourOfDay, minute: 0, second: 0, of: readyDay) ?? readyDay
            return PurchaseItem(
                id: id,
                title: title,
                priceMinorUnits: euros * 100,
                waitOption: option,
                createdAt: readyAt.addingTimeInterval(-option.timeInterval),
                readyAt: readyAt,
                note: note,
                productURLString: url,
                motivationTags: tags
            )
        }

        func decided(
            _ title: String,
            _ euros: Int,
            _ status: PurchaseStatus,
            daysAgo: Double,
            note: String? = nil,
            tags: [MotivationTag] = []
        ) -> PurchaseItem {
            let decidedAt = now.addingTimeInterval(-daysAgo * day)
            return PurchaseItem(
                title: title,
                priceMinorUnits: euros * 100,
                status: status,
                waitOption: .sevenDays,
                createdAt: decidedAt.addingTimeInterval(-7 * day),
                readyAt: decidedAt.addingTimeInterval(-2 * hour),
                decidedAt: decidedAt,
                motivationTags: tags,
                decisionNote: note
            )
        }

        return [
            waiting(
                id: headphonesID,
                "Noise-cancelling headphones",
                249,
                .sevenDays,
                days: 3, at: 18,
                note: "My current pair still works. Decide after the weekend.",
                url: "https://example.com/headphones",
                tags: [.discount, .excited]
            ),
            waiting("Minimal desk lamp", 89, .fiveDays, days: 4, at: 9, tags: [.justWantIt]),
            waiting("Trail running shoes", 139, .fourteenDays, days: 9, at: 18, tags: [.replacement]),
            waiting("Espresso machine", 429, .thirtyDays, days: 21, at: 9, tags: [.fomo]),
            waiting("Smartwatch", 299, .sevenDays, days: -1, at: 9, tags: [.excited]),
            decided("Limited sneaker drop", 220, .notBought, daysAgo: 2, note: "The hype faded in two days.", tags: [.fomo]),
            decided("Gaming chair", 349, .notBought, daysAgo: 6, note: "My chair is fine.", tags: [.discount]),
            decided("Rain jacket", 120, .bought, daysAgo: 9, note: "Needed it for the trip.", tags: [.workNeed]),
            decided("Mechanical keyboard", 165, .notBought, daysAgo: 14, tags: [.justWantIt])
        ]
    }
}
#endif
