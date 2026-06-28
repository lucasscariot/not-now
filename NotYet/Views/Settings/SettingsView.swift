import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var defaultCurrencyCode = AppPreferences.defaultCurrencyCode
    @AppStorage(AppPreferences.defaultWaitOptionRawValueKey) private var defaultWaitOptionRawValue = AppPreferences.defaultWaitOptionRawValue
    @AppStorage(AppPreferences.remindersEnabledKey) private var remindersEnabled = AppPreferences.defaultRemindersEnabled
    @AppStorage(AppPreferences.reminderHourKey) private var reminderHour = AppPreferences.defaultReminderHour
    @AppStorage(AppPreferences.reminderMinuteKey) private var reminderMinute = AppPreferences.defaultReminderMinute

    private var reminderDateBinding: Binding<Date> {
        Binding {
            AppPreferences.reminderTime(hour: reminderHour, minute: reminderMinute).date()
        } set: { newValue in
            let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            reminderHour = components.hour ?? AppPreferences.defaultReminderHour
            reminderMinute = components.minute ?? AppPreferences.defaultReminderMinute
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    currencyCard
                    delayCard
                    reminderCard
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var currencyCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Default currency")
                    .font(.headline)

                Picker("Default currency", selection: $defaultCurrencyCode) {
                    ForEach(AppPreferences.supportedCurrencyCodes, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.segmented)

                Text("New items and the Saved dashboard total use this currency.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var delayCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Default wait window")
                    .font(.headline)

                Picker("Default wait window", selection: $defaultWaitOptionRawValue) {
                    ForEach(WaitOption.allCases) { option in
                        Text("\(option.title) · \(option.subtitle)").tag(option.rawValue)
                    }
                }
                .pickerStyle(.inline)
            }
        }
    }

    private var reminderCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Toggle("Reminders", isOn: $remindersEnabled)
                    .font(.headline)

                if remindersEnabled {
                    DatePicker(
                        "Reminder time",
                        selection: reminderDateBinding,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.compact)
                }

                Text(remindersEnabled ? "New reminders are scheduled after the selected wait window at this time." : "New items still become ready, but no local notification is scheduled.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }
}
