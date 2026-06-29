import Foundation

enum AppPreferences {
    static let defaultCurrencyCodeKey = "defaultCurrencyCode"
    static let defaultWaitOptionRawValueKey = "defaultWaitOptionRawValue"
    static let preferredWaitOptionRawValuesKey = "preferredWaitOptionRawValues"
    static let remindersEnabledKey = "remindersEnabled"
    static let reminderHourKey = "reminderHour"
    static let reminderMinuteKey = "reminderMinute"

    static let defaultCurrencyCode = "EUR"
    static let defaultWaitOptionRawValue = WaitOption.fiveDays.rawValue
    static let defaultPreferredWaitOptionRawValues = WaitOption.allCases.map(\.rawValue).joined(separator: ",")
    static let defaultRemindersEnabled = true
    static let defaultReminderHour = 9
    static let defaultReminderMinute = 0

    static let supportedCurrencyCodes = ["EUR", "GBP", "USD"]

    static func waitOption(from rawValue: String) -> WaitOption {
        WaitOption(rawValue: rawValue) ?? .fiveDays
    }

    static func waitOptions(from rawValues: String) -> [WaitOption] {
        let selectedRawValues = Set(
            rawValues
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        )
        let selectedOptions = WaitOption.allCases.filter { selectedRawValues.contains($0.rawValue) }
        return selectedOptions.isEmpty ? WaitOption.allCases : selectedOptions
    }

    static func rawValue(for waitOptions: [WaitOption]) -> String {
        let selectedOptions = Set(waitOptions)
        let orderedOptions = WaitOption.allCases.filter { selectedOptions.contains($0) }
        let options = orderedOptions.isEmpty ? WaitOption.allCases : orderedOptions
        return options.map(\.rawValue).joined(separator: ",")
    }

    static func reminderTime(hour: Int, minute: Int) -> ReminderTime {
        ReminderTime(
            hour: min(max(hour, 0), 23),
            minute: min(max(minute, 0), 59)
        )
    }
}
