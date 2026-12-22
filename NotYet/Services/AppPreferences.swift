import Foundation

enum AppPreferences {
    static let defaultCurrencyCodeKey = "defaultCurrencyCode"
    static let defaultWaitOptionRawValueKey = "defaultWaitOptionRawValue"
    static let remindersEnabledKey = "remindersEnabled"
    static let reminderHourKey = "reminderHour"
    static let reminderMinuteKey = "reminderMinute"
    static let hasCompletedFirstCaptureKey = "hasCompletedFirstCapture"
    static let launchCountKey = "launchCount"
    static let reviewAskDatesKey = "reviewAskDates"
    static let reviewLastAskedVersionKey = "reviewLastAskedVersion"

    static let defaultCurrencyCode = "EUR"
    static let defaultWaitOptionRawValue = WaitOption.fiveDays.rawValue
    static let defaultRemindersEnabled = true
    static let defaultReminderHour = 9
    static let defaultReminderMinute = 0

    static let supportedCurrencyCodes = ["EUR", "GBP", "USD"]

    static func waitOption(from rawValue: String) -> WaitOption {
        WaitOption(rawValue: rawValue) ?? .fiveDays
    }

    static func reminderTime(hour: Int, minute: Int) -> ReminderTime {
        ReminderTime(
            hour: min(max(hour, 0), 23),
            minute: min(max(minute, 0), 59)
        )
    }
}
