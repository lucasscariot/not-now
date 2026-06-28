import SwiftData
import SwiftUI

struct NewPurchaseView: View {
    let onFinished: (String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var priceInput = ""
    @State private var selectedWaitOption: WaitOption = .fiveDays
    @State private var formError: String?
    @State private var isSaving = false

    private let moneyFormatter = MoneyFormatter()

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isPriceValid: Bool {
        moneyFormatter.isValidPriceInput(priceInput)
    }

    private var canSubmit: Bool {
        !trimmedTitle.isEmpty && isPriceValid && !isSaving
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.lg) {
                        header
                        createCard
                        waitWindowCard
                    }
                    .padding(AppSpacing.md)
                }

                PrimaryButton(
                    title: "Start waiting",
                    isLoading: isSaving,
                    isDisabled: !canSubmit,
                    action: startWaiting
                )
                .padding(AppSpacing.md)
                .background(.ultraThinMaterial)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            IconButton(systemName: "chevron.left", accessibilityLabel: "Back") {
                dismiss()
            }

            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("New Purchase")
                    .font(.largeTitle.weight(.bold))

                Text("Jot it down now so you can decide later.")
                    .font(.body)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var createCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Create a new wait")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                TextField("What do you want?", text: $title)
                    .textInputAutocapitalization(.sentences)
                    .font(.title3.weight(.semibold))
                    .padding(AppSpacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.subtleBackground)
                    )
                    .accessibilityLabel("What do you want?")

                PriceInputView(value: $priceInput, isValid: isPriceValid)

                if let formError {
                    Text(formError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var waitWindowCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Wait window")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                WaitOptionPicker(selectedOption: $selectedWaitOption)

                Text("We'll notify you in \(selectedWaitOption.durationCopy) to revisit this decision.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private func startWaiting() {
        guard canSubmit else { return }

        isSaving = true
        formError = nil

        do {
            let service = PurchaseItemService(context: modelContext)
            let item = try service.createItem(
                title: title,
                priceMinorUnits: moneyFormatter.parseToMinorUnits(priceInput),
                currencyCode: "EUR",
                waitOption: selectedWaitOption
            )

            Task { @MainActor in
                var warning: String?
                let notificationsAllowed = await NotificationService.shared.requestPermissionIfNeeded()

                if notificationsAllowed {
                    do {
                        let identifier = try await NotificationService.shared.scheduleReminder(for: item)
                        item.notificationIdentifier = identifier
                        try modelContext.save()
                    } catch {
                        warning = "Item saved. We couldn't schedule a reminder."
                    }
                } else {
                    warning = "Item saved. Notifications are disabled, so you won't get a reminder."
                }

                isSaving = false
                onFinished(warning)
            }
        } catch {
            isSaving = false
            formError = (error as? LocalizedError)?.errorDescription ?? "Couldn't save this item."
        }
    }
}
