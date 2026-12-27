import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var mainCurrencyCode = AppPreferences.defaultCurrencyCode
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

    private var selectedDefaultWaitOption: WaitOption {
        AppPreferences.waitOption(from: defaultWaitOptionRawValue)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    currencyCard
                    delayCard
                    reminderCard

                    if UIApplication.shared.supportsAlternateIcons {
                        AppIconCard()
                    }
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: normalizeDefaultWaitOption)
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
                Text("Main currency")
                    .font(.headline)

                Picker("Main currency", selection: $mainCurrencyCode) {
                    ForEach(AppPreferences.supportedCurrencyCodes, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.segmented)

                Text("New items use this currency by default. Dashboard totals are converted to it.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var delayCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    Text("Default wait window")
                        .font(.headline)

                    Spacer(minLength: AppSpacing.sm)

                    Menu {
                        ForEach(WaitOption.allCases) { option in
                            Button {
                                defaultWaitOptionRawValue = option.rawValue
                            } label: {
                                if option == selectedDefaultWaitOption {
                                    Label("\(option.title) · \(option.subtitle)", systemImage: "checkmark")
                                } else {
                                    Text("\(option.title) · \(option.subtitle)")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: AppSpacing.xs) {
                            Text(selectedDefaultWaitOption.title)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)

                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .font(.body)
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

    private func normalizeDefaultWaitOption() {
        if WaitOption(rawValue: defaultWaitOptionRawValue) == nil {
            defaultWaitOptionRawValue = AppPreferences.defaultWaitOptionRawValue
        }
    }
}
