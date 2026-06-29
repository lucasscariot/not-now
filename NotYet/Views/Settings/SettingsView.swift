import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var defaultCurrencyCode = AppPreferences.defaultCurrencyCode
    @AppStorage(AppPreferences.defaultWaitOptionRawValueKey) private var defaultWaitOptionRawValue = AppPreferences.defaultWaitOptionRawValue
    @AppStorage(AppPreferences.preferredWaitOptionRawValuesKey) private var preferredWaitOptionRawValues = AppPreferences.defaultPreferredWaitOptionRawValues
    @AppStorage(AppPreferences.remindersEnabledKey) private var remindersEnabled = AppPreferences.defaultRemindersEnabled
    @AppStorage(AppPreferences.reminderHourKey) private var reminderHour = AppPreferences.defaultReminderHour
    @AppStorage(AppPreferences.reminderMinuteKey) private var reminderMinute = AppPreferences.defaultReminderMinute

    private var preferredWaitOptions: [WaitOption] {
        AppPreferences.waitOptions(from: preferredWaitOptionRawValues)
    }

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
            .onAppear(perform: normalizeDelayPreferences)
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
                    ForEach(preferredWaitOptions) { option in
                        Text("\(option.title) · \(option.subtitle)").tag(option.rawValue)
                    }
                }
                .pickerStyle(.inline)

                Divider()

                Text("Wait windows")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                VStack(spacing: AppSpacing.sm) {
                    ForEach(WaitOption.allCases) { option in
                        Toggle(isOn: preferredWaitOptionBinding(for: option)) {
                            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                                Text(option.title)
                                    .font(.subheadline.weight(.semibold))

                                Text(option.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                        }
                        .toggleStyle(.switch)
                    }
                }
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

    private func preferredWaitOptionBinding(for option: WaitOption) -> Binding<Bool> {
        Binding {
            preferredWaitOptions.contains(option)
        } set: { isSelected in
            var options = preferredWaitOptions

            if isSelected {
                if !options.contains(option) {
                    options.append(option)
                }
            } else if options.count > 1 {
                options.removeAll { $0 == option }
            }

            preferredWaitOptionRawValues = AppPreferences.rawValue(for: options)
            normalizeDefaultWaitOption(preferredOptions: AppPreferences.waitOptions(from: preferredWaitOptionRawValues))
        }
    }

    private func normalizeDelayPreferences() {
        let options = preferredWaitOptions
        preferredWaitOptionRawValues = AppPreferences.rawValue(for: options)
        normalizeDefaultWaitOption(preferredOptions: options)
    }

    private func normalizeDefaultWaitOption(preferredOptions: [WaitOption]) {
        let defaultWaitOption = AppPreferences.waitOption(from: defaultWaitOptionRawValue)

        if !preferredOptions.contains(defaultWaitOption) {
            defaultWaitOptionRawValue = preferredOptions.first?.rawValue ?? AppPreferences.defaultWaitOptionRawValue
        }
    }
}
