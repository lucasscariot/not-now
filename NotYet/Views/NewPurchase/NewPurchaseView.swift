import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct NewPurchaseView: View {
    let onFinished: (String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var defaultCurrencyCode = AppPreferences.defaultCurrencyCode
    @AppStorage(AppPreferences.defaultWaitOptionRawValueKey) private var defaultWaitOptionRawValue = AppPreferences.defaultWaitOptionRawValue
    @AppStorage(AppPreferences.preferredWaitOptionRawValuesKey) private var preferredWaitOptionRawValues = AppPreferences.defaultPreferredWaitOptionRawValues
    @AppStorage(AppPreferences.remindersEnabledKey) private var remindersEnabled = AppPreferences.defaultRemindersEnabled
    @AppStorage(AppPreferences.reminderHourKey) private var reminderHour = AppPreferences.defaultReminderHour
    @AppStorage(AppPreferences.reminderMinuteKey) private var reminderMinute = AppPreferences.defaultReminderMinute

    @State private var title = ""
    @State private var priceInput = ""
    @State private var selectedWaitOption: WaitOption = .fiveDays
    @State private var note = ""
    @State private var productLink = ""
    @State private var selectedMotivationTags: Set<MotivationTag> = []
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoPreviews: [UIImage] = []
    @State private var formError: String?
    @State private var isSaving = false

    private let moneyFormatter = MoneyFormatter()
    private let imageAttachmentService = ImageAttachmentService()

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isPriceValid: Bool {
        moneyFormatter.isValidPriceInput(priceInput)
    }

    private var canSubmit: Bool {
        !trimmedTitle.isEmpty && isPriceValid && !isSaving
    }

    private var reminderTime: ReminderTime {
        AppPreferences.reminderTime(hour: reminderHour, minute: reminderMinute)
    }

    private var preferredWaitOptions: [WaitOption] {
        AppPreferences.waitOptions(from: preferredWaitOptionRawValues)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.lg) {
                        header
                        createCard
                        waitWindowCard
                        motivationCard
                        attachmentsCard
                    }
                    .padding(AppSpacing.md)
                }

                PrimaryButton(
                    title: "Start cooldown",
                    isLoading: isSaving,
                    isDisabled: !canSubmit,
                    action: {
                        Task {
                            await startWaiting()
                        }
                    }
                )
                .padding(AppSpacing.md)
                .background(.ultraThinMaterial)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear {
                selectedWaitOption = defaultWaitOption()
            }
            .onChange(of: selectedPhotoItems) { _, newItems in
                Task {
                    await loadPhotoPreviews(from: newItems)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            IconButton(systemName: "chevron.left", accessibilityLabel: "Back") {
                dismiss()
            }

            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Pause a purchase")
                    .font(.largeTitle.weight(.bold))

                Text("Save the impulse here before you spend.")
                    .font(.body)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var createCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("What are you tempted to buy?")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                TextField("Item name", text: $title)
                    .textInputAutocapitalization(.sentences)
                    .font(.title3.weight(.semibold))
                    .padding(AppSpacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.subtleBackground)
                    )
                    .accessibilityLabel("Item name")

                PriceInputView(value: $priceInput, isValid: isPriceValid, currencyCode: defaultCurrencyCode)

                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Add note (optional)")
                        .font(.subheadline.weight(.semibold))

                    TextEditor(text: $note)
                        .frame(minHeight: 92)
                        .padding(AppSpacing.sm)
                        .scrollContentBackground(.hidden)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(AppTheme.subtleBackground)
                        )
                        .accessibilityLabel("Add note optional")
                }

                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Add link (optional)")
                        .font(.subheadline.weight(.semibold))

                    TextField("https://example.com/product", text: $productLink)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body)
                        .padding(AppSpacing.md)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(AppTheme.subtleBackground)
                        )
                        .accessibilityLabel("Add link optional")
                }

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

                WaitOptionPicker(selectedOption: $selectedWaitOption, options: preferredWaitOptions)

                Text(helperText)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var motivationCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("What's driving this?")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                MotivationTagPicker(selectedTags: $selectedMotivationTags)
            }
        }
    }

    private var attachmentsCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Add images (optional)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                PhotosPicker(selection: $selectedPhotoItems, maxSelectionCount: 4, matching: .images) {
                    Label("Choose images", systemImage: "photo.on.rectangle.angled")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                if !selectedPhotoPreviews.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: AppSpacing.sm) {
                            ForEach(Array(selectedPhotoPreviews.enumerated()), id: \.offset) { _, image in
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 74, height: 74)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
    }

    private var helperText: String {
        guard remindersEnabled else {
            return "This will be ready in \(selectedWaitOption.durationCopy). Reminders are off."
        }

        let reminderDate = reminderTime.date()
        return "We'll notify you in \(selectedWaitOption.durationCopy) at \(DateFormatting.time(reminderDate)) to revisit this decision."
    }

    @MainActor
    private func startWaiting() async {
        guard canSubmit else { return }

        isSaving = true
        formError = nil
        var savedImageFileNames: [String] = []

        do {
            let itemID = UUID()
            let selectedImageData = try await loadImageData(from: selectedPhotoItems)
            savedImageFileNames = try imageAttachmentService.saveImages(selectedImageData, for: itemID)
            let service = PurchaseItemService(context: modelContext)
            let item = try service.createItem(
                id: itemID,
                title: title,
                priceMinorUnits: moneyFormatter.parseToMinorUnits(priceInput),
                currencyCode: defaultCurrencyCode,
                waitOption: selectedWaitOption,
                reminderTime: remindersEnabled ? reminderTime : nil,
                note: note,
                productURLString: productLink,
                imageFileNames: savedImageFileNames,
                motivationTags: orderedMotivationTags()
            )

            var warning: String?

            if remindersEnabled {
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
            }

            isSaving = false
            onFinished(warning)
        } catch {
            imageAttachmentService.deleteImages(named: savedImageFileNames)
            isSaving = false
            formError = (error as? LocalizedError)?.errorDescription ?? "Couldn't save this item."
        }
    }

    private func defaultWaitOption() -> WaitOption {
        let defaultOption = AppPreferences.waitOption(from: defaultWaitOptionRawValue)
        return preferredWaitOptions.contains(defaultOption) ? defaultOption : preferredWaitOptions[0]
    }

    private func orderedMotivationTags() -> [MotivationTag] {
        MotivationTag.allCases.filter { selectedMotivationTags.contains($0) }
    }

    @MainActor
    private func loadPhotoPreviews(from items: [PhotosPickerItem]) async {
        var previews: [UIImage] = []

        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                previews.append(image)
            }
        }

        selectedPhotoPreviews = previews
    }

    private func loadImageData(from items: [PhotosPickerItem]) async throws -> [Data] {
        var imageData: [Data] = []

        for item in items {
            if let data = try await item.loadTransferable(type: Data.self) {
                imageData.append(data)
            }
        }

        return imageData
    }
}

struct MotivationTagPicker: View {
    @Binding var selectedTags: Set<MotivationTag>

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 112), spacing: AppSpacing.sm)],
            alignment: .leading,
            spacing: AppSpacing.sm
        ) {
            ForEach(MotivationTag.allCases) { tag in
                Button {
                    toggle(tag)
                } label: {
                    Text(tag.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, AppSpacing.sm)
                        .foregroundStyle(selectedTags.contains(tag) ? .white : .primary)
                        .background(
                            Capsule(style: .continuous)
                                .fill(selectedTags.contains(tag) ? AppTheme.accent : AppTheme.subtleBackground)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selectedTags.contains(tag) ? [.isSelected] : [])
            }
        }
    }

    private func toggle(_ tag: MotivationTag) {
        if selectedTags.contains(tag) {
            selectedTags.remove(tag)
        } else {
            selectedTags.insert(tag)
        }
    }
}
