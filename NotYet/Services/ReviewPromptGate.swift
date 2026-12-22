import Foundation

/// Decides whether the app may ask for an App Store rating.
///
/// The state lives only in `UserDefaults` on this device. Checking never uses up an ask:
/// call `recordAsk` only when the system prompt is actually requested.
struct ReviewPromptGate {
    static let minimumLaunches = 2
    static let minimumDecisions = 2
    static let minimumInterval: TimeInterval = 60 * 24 * 60 * 60
    static let maximumAsksPerYear = 3
    static let year: TimeInterval = 365 * 24 * 60 * 60

    private let defaults: UserDefaults
    private let appVersion: String

    init(
        defaults: UserDefaults = .standard,
        appVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    ) {
        self.defaults = defaults
        self.appVersion = appVersion
    }

    private var askDates: [Date] {
        defaults.array(forKey: AppPreferences.reviewAskDatesKey) as? [Date] ?? []
    }

    func recordLaunch() {
        let launches = defaults.integer(forKey: AppPreferences.launchCountKey)
        defaults.set(launches + 1, forKey: AppPreferences.launchCountKey)
    }

    func canAsk(decisionCount: Int, isForeground: Bool, now: Date = Date()) -> Bool {
        guard isForeground,
              decisionCount >= Self.minimumDecisions,
              defaults.integer(forKey: AppPreferences.launchCountKey) >= Self.minimumLaunches,
              defaults.string(forKey: AppPreferences.reviewLastAskedVersionKey) != appVersion
        else { return false }

        if let lastAsk = askDates.max(), now.timeIntervalSince(lastAsk) < Self.minimumInterval {
            return false
        }

        return asksInPastYear(from: now).count < Self.maximumAsksPerYear
    }

    func recordAsk(now: Date = Date()) {
        defaults.set(asksInPastYear(from: now) + [now], forKey: AppPreferences.reviewAskDatesKey)
        defaults.set(appVersion, forKey: AppPreferences.reviewLastAskedVersionKey)
    }

    private func asksInPastYear(from now: Date) -> [Date] {
        askDates.filter { now.timeIntervalSince($0) < Self.year }
    }
}
