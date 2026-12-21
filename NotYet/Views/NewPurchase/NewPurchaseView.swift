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
    @AppStorage(AppPreferences.remindersEnabledKey) private var remindersEnabled = AppPreferences.defaultRemindersEnabled
    @AppStorage(AppPreferences.reminderHourKey) private var reminderHour = AppPreferences.defaultReminderHour
    @AppStorage(AppPreferences.reminderMinuteKey) private var reminderMinute = AppPreferences.defaultReminderMinute

    @State private var title = ""
    @State private var priceInput = ""
    @State private var itemCurrencyCode = AppPreferences.defaultCurrencyCode
    @State private var selectedWaitOption: WaitOption = .fiveDays
    @State private var note = ""
    @State private var productLink = ""
    @State private var selectedMotivationTags: Set<MotivationTag> = []
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoPreviews: [UIImage] = []
    @State private var formError: String?
    @State private var isSaving = false
    @State private var isFetchingProductDetails = false
    @State private var productFetchMessage: String?
    @State private var productFetchFailed = false
    @State private var isShowingOptionalDetails = false

    @FocusState private var isTitleFocused: Bool

    private let moneyFormatter = MoneyFormatter()
    private let imageAttachmentService = ImageAttachmentService()
    private let productDetailsFetcher = ProductDetailsFetcher()

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isPriceValid: Bool {
        moneyFormatter.isValidPriceInput(priceInput)
    }

    private var canSubmit: Bool {
        !trimmedTitle.isEmpty && isPriceValid && !isSaving && !isFetchingProductDetails
    }

    private var canFetchProductDetails: Bool {
        !productLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isFetchingProductDetails
            && !isSaving
    }

    private var reminderTime: ReminderTime {
        AppPreferences.reminderTime(hour: reminderHour, minute: reminderMinute)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.lg) {
                        header
                        createCard
                        waitWindowCard
                        optionalDetailsCard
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
                itemCurrencyCode = defaultCurrencyCode
                selectedWaitOption = defaultWaitOption()
                #if DEBUG
                if ScreenshotDemo.opensNewPurchase {
                    productLink = "https://example.com/sneakers"
                    title = "Limited edition sneakers"
                    priceInput = "180"
                    selectedWaitOption = .sevenDays
                    selectedMotivationTags = [.fomo, .excited]
                    return
                }
                #endif
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isTitleFocused = true
                }
            }
            .onChange(of: selectedPhotoItems) { _, newItems in
                Task {
                    await loadPhotoPreviews(from: newItems)
                }
            }
            .onChange(of: productLink) { _, _ in
                productFetchMessage = nil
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

                productLinkField

                Divider()

                TextField("Item name", text: $title)
                    .textInputAutocapitalization(.sentences)
                    .font(.title3.weight(.semibold))
                    .focused($isTitleFocused)
                    .padding(AppSpacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.subtleBackground)
                    )
                    .accessibilityLabel("Item name")

                PriceInputView(value: $priceInput, isValid: isPriceValid, currencyCode: itemCurrencyCode)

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

                Text(helperText)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var optionalDetailsCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isShowingOptionalDetails.toggle()
                    }
                } label: {
                    HStack(spacing: AppSpacing.md) {
                        VStack(alignment: .leading, spacing: AppSpacing.xs) {
                            Text(isShowingOptionalDetails ? "Optional details" : "Add details")
                                .font(.headline)
                                .foregroundStyle(.primary)

                            Text("Note, motivation, or images")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.secondaryText)
                        }

                        Spacer(minLength: AppSpacing.sm)

                        Image(systemName: "chevron.down")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryText)
                            .rotationEffect(.degrees(isShowingOptionalDetails ? 180 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isShowingOptionalDetails ? "Hide optional details" : "Add optional details")

                if isShowingOptionalDetails {
                    Divider()

                    noteField
                    motivationField
                    imagesField
                }
            }
        }
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Note")
                .font(.subheadline.weight(.semibold))

            TextEditor(text: $note)
                .frame(minHeight: 92)
                .padding(AppSpacing.sm)
                .scrollContentBackground(.hidden)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(AppTheme.subtleBackground)
                )
                .accessibilityLabel("Optional note")
        }
    }

    private var productLinkField: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Product link (optional)")
                .font(.subheadline.weight(.semibold))

            Text("Paste a product page and we'll fill in what we can.")
                .font(.footnote)
                .foregroundStyle(AppTheme.secondaryText)

            HStack(spacing: AppSpacing.sm) {
                TextField("https://shop.com/product", text: $productLink)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .font(.body)
                    .padding(AppSpacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.subtleBackground)
                    )
                    .accessibilityLabel("Product link optional")
                    .onSubmit {
                        guard canFetchProductDetails else { return }
                        Task {
                            await fetchProductDetails()
                        }
                    }

                Button {
                    Task {
                        await fetchProductDetails()
                    }
                } label: {
                    Group {
                        if isFetchingProductDetails {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("Fetch")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .frame(minWidth: 48, minHeight: 28)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(!canFetchProductDetails)
                .accessibilityLabel("Fetch product details")
            }

            if let productFetchMessage {
                Label(
                    productFetchMessage,
                    systemImage: productFetchFailed ? "exclamationmark.circle.fill" : "checkmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(productFetchFailed ? Color.red : AppTheme.success)
            }
        }
    }

    private var motivationField: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("What's driving this?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryText)

            MotivationTagPicker(selectedTags: $selectedMotivationTags)
        }
    }

    private var imagesField: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Images")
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
                currencyCode: itemCurrencyCode,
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
        AppPreferences.waitOption(from: defaultWaitOptionRawValue)
    }

    private func orderedMotivationTags() -> [MotivationTag] {
        MotivationTag.allCases.filter { selectedMotivationTags.contains($0) }
    }

    @MainActor
    private func fetchProductDetails() async {
        guard canFetchProductDetails else { return }

        isFetchingProductDetails = true
        productFetchMessage = nil
        productFetchFailed = false
        formError = nil
        defer { isFetchingProductDetails = false }

        do {
            let details = try await productDetailsFetcher.fetch(from: productLink)

            if let fetchedTitle = details.title {
                title = fetchedTitle
            }
            if let fetchedPrice = details.priceMinorUnits {
                priceInput = moneyFormatter.inputString(minorUnits: fetchedPrice)
            }
            if let fetchedCurrency = details.currencyCode {
                itemCurrencyCode = fetchedCurrency
            }

            switch (details.title, details.priceMinorUnits) {
            case (.some, .some):
                productFetchMessage = "Name and price filled in. Check them before saving."
            case (.some, .none):
                productFetchMessage = "Name filled in. We couldn't find a price."
            case (.none, .some):
                productFetchMessage = "Price filled in. Add or check the name."
            case (.none, .none):
                break
            }
        } catch is CancellationError {
            return
        } catch {
            productFetchFailed = true
            productFetchMessage = (error as? LocalizedError)?.errorDescription
                ?? "We couldn't fetch this product. Add the details manually."
        }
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
