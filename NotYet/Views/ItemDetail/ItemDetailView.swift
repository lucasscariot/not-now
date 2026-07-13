import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct ItemDetailView: View {
    let item: PurchaseItem
    let onDeleted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var now = Date()
    @State private var isShowingEdit = false
    @State private var isConfirmingDelete = false
    @State private var decisionFeedback: DecisionFeedback?

    private let moneyFormatter = MoneyFormatter()
    private let imageAttachmentService = ImageAttachmentService()

    private var isReadyForDecision: Bool {
        item.status == .readyForDecision || (item.status == .waiting && item.readyAt <= now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    overviewCard
                    detailsCard

                    if !item.imageFileNames.isEmpty {
                        imagesCard
                    }

                    if isReadyForDecision {
                        decisionCard
                    } else if item.status == .waiting {
                        earlyNotBoughtCard
                    }
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Item Detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !item.status.isDecided {
                        Button {
                            isShowingEdit = true
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .accessibilityLabel("Edit item")
                    }

                    Button(role: .destructive) {
                        isConfirmingDelete = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Delete item")
                }
            }
            .onAppear {
                now = Date()
            }
            .sheet(isPresented: $isShowingEdit) {
                EditPurchaseView(item: item) {
                    now = Date()
                }
            }
            .confirmationDialog("Delete this item?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete item", role: .destructive, action: deleteItem)
                Button("Cancel", role: .cancel) {}
            }
            .decisionFeedbackOverlay($decisionFeedback)
        }
    }

    private var overviewCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text(item.title)
                            .font(.title2.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)

                        if let priceMinorUnits = item.priceMinorUnits {
                            Text(moneyFormatter.format(minorUnits: priceMinorUnits, currencyCode: item.currencyCode))
                                .font(.headline)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }

                    Spacer(minLength: AppSpacing.sm)

                    Text(statusTitle)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xs)
                        .foregroundStyle(statusColor)
                        .background(
                            Capsule(style: .continuous)
                                .fill(statusColor.opacity(0.16))
                        )
                }

                if !item.motivationTags.isEmpty {
                    TagList(tags: item.motivationTags.map(\.displayTitle))
                }

                if let note = item.note {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(AppTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let productURLString = item.productURLString,
                   let url = URL(string: productURLString) {
                    Link(destination: url) {
                        Label(productURLString, systemImage: "link")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var detailsCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Timeline")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                DetailRow(label: "Created", value: DateFormatting.dateTime(item.createdAt))
                DetailRow(label: "Wait window", value: "\(item.waitOption.title) · \(item.waitOption.subtitle)")
                DetailRow(label: "Ready", value: DateFormatting.dateTime(item.readyAt))

                if let decidedAt = item.decidedAt {
                    DetailRow(label: "Decision", value: DateFormatting.dateTime(decidedAt))
                }

                if let decisionNote = item.decisionNote {
                    DetailRow(label: "Decision note", value: decisionNote)
                }
            }
        }
    }

    private var imagesCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Images")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                ImageAttachmentStrip(fileNames: item.imageFileNames)
            }
        }
    }

    private var decisionCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Ready for decision")
                    .font(.headline)

                HStack(spacing: AppSpacing.sm) {
                    Button("Bought") {
                        markBought()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)

                    Button("Not Bought") {
                        markNotBought()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(AppTheme.success)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var earlyNotBoughtCard: some View {
        CardContainer {
            HStack(alignment: .center, spacing: AppSpacing.md) {
                Text("Still cooling off")
                    .font(.headline)

                Spacer(minLength: AppSpacing.sm)

                Button {
                    markNotBought()
                } label: {
                    Label("Decide no", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(AppTheme.success)
                .accessibilityLabel("Decide not to buy now")
            }
        }
    }

    private var statusTitle: String {
        if item.status == .waiting && item.readyAt <= now {
            return PurchaseStatus.readyForDecision.displayTitle
        }

        return item.status.displayTitle
    }

    private var statusColor: Color {
        switch item.status {
        case .waiting:
            return item.readyAt <= now ? AppTheme.warning : AppTheme.accent
        case .readyForDecision:
            return AppTheme.warning
        case .bought:
            return .primary
        case .notBought:
            return AppTheme.success
        }
    }

    private func markBought() {
        cancelReminder()

        do {
            try PurchaseItemService(context: modelContext).markBought(item)
            now = Date()
            presentDecisionFeedback(.bought(), binding: $decisionFeedback)
        } catch {
            assertionFailure("Failed to mark item bought: \(error)")
        }
    }

    private func markNotBought() {
        cancelReminder()

        do {
            try PurchaseItemService(context: modelContext).markNotBought(item)
            now = Date()
            presentDecisionFeedback(
                .notBought(item: item, items: items),
                binding: $decisionFeedback
            )
        } catch {
            assertionFailure("Failed to mark item not bought: \(error)")
        }
    }

    private func deleteItem() {
        cancelReminder()
        imageAttachmentService.deleteImages(named: item.imageFileNames)

        do {
            try PurchaseItemService(context: modelContext).delete(item)
            onDeleted()
            dismiss()
        } catch {
            assertionFailure("Failed to delete item: \(error)")
        }
    }

    private func cancelReminder() {
        guard let identifier = item.notificationIdentifier else { return }
        NotificationService.shared.cancelReminder(identifier: identifier)
    }
}

private struct EditPurchaseView: View {
    let item: PurchaseItem
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @AppStorage(AppPreferences.defaultCurrencyCodeKey) private var defaultCurrencyCode = AppPreferences.defaultCurrencyCode
    @AppStorage(AppPreferences.remindersEnabledKey) private var remindersEnabled = AppPreferences.defaultRemindersEnabled
    @AppStorage(AppPreferences.reminderHourKey) private var reminderHour = AppPreferences.defaultReminderHour
    @AppStorage(AppPreferences.reminderMinuteKey) private var reminderMinute = AppPreferences.defaultReminderMinute

    @State private var title: String
    @State private var priceInput: String
    @State private var currencyCode: String
    @State private var selectedWaitOption: WaitOption
    @State private var note: String
    @State private var productLink: String
    @State private var existingImageFileNames: [String]
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoPreviews: [UIImage] = []
    @State private var selectedMotivationTags: Set<MotivationTag>
    @State private var formError: String?
    @State private var isSaving = false

    private let moneyFormatter = MoneyFormatter()
    private let imageAttachmentService = ImageAttachmentService()

    init(item: PurchaseItem, onSaved: @escaping () -> Void) {
        self.item = item
        self.onSaved = onSaved
        _title = State(initialValue: item.title)
        _priceInput = State(initialValue: MoneyFormatter().inputString(minorUnits: item.priceMinorUnits))
        _currencyCode = State(initialValue: item.currencyCode)
        _selectedWaitOption = State(initialValue: item.waitOption)
        _note = State(initialValue: item.note ?? "")
        _productLink = State(initialValue: item.productURLString ?? "")
        _existingImageFileNames = State(initialValue: item.imageFileNames)
        _selectedMotivationTags = State(initialValue: Set(item.motivationTags))
    }

    private var isPriceValid: Bool {
        moneyFormatter.isValidPriceInput(priceInput)
    }

    private var canSubmit: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && isPriceValid && !isSaving
    }

    private var reminderTime: ReminderTime {
        AppPreferences.reminderTime(hour: reminderHour, minute: reminderMinute)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    formCard
                    waitWindowCard
                    motivationCard
                    imagesCard
                }
                .padding(AppSpacing.md)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        Task {
                            await save()
                        }
                    }
                    .disabled(!canSubmit)
                }
            }
            .onAppear {
                if currencyCode.isEmpty {
                    currencyCode = defaultCurrencyCode
                }
            }
            .onChange(of: selectedPhotoItems) { _, newItems in
                Task {
                    await loadPhotoPreviews(from: newItems)
                }
            }
        }
    }

    private var formCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                TextField("What do you want?", text: $title)
                    .textInputAutocapitalization(.sentences)
                    .font(.title3.weight(.semibold))
                    .padding(AppSpacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.subtleBackground)
                    )

                Picker("Currency", selection: $currencyCode) {
                    ForEach(AppPreferences.supportedCurrencyCodes, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.segmented)

                PriceInputView(value: $priceInput, isValid: isPriceValid, currencyCode: currencyCode)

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

                WaitOptionPicker(selectedOption: $selectedWaitOption)

                Text("Changing the wait window restarts the cooling-off period.")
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

    private var imagesCard: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Add images (optional)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                if !existingImageFileNames.isEmpty {
                    EditableImageStrip(fileNames: existingImageFileNames) { fileName in
                        existingImageFileNames.removeAll { $0 == fileName }
                    }
                }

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

    @MainActor
    private func save() async {
        guard canSubmit else { return }

        isSaving = true
        formError = nil
        var addedImageFileNames: [String] = []

        do {
            let selectedImageData = try await loadImageData(from: selectedPhotoItems)
            addedImageFileNames = try imageAttachmentService.saveImages(selectedImageData, for: item.id)
            let updatedImageFileNames = existingImageFileNames + addedImageFileNames
            let removedImageFileNames = item.imageFileNames.filter { !existingImageFileNames.contains($0) }
            let existingNotificationIdentifier = item.notificationIdentifier
            let shouldUpdateWaitWindow = selectedWaitOption != item.waitOption

            if let existingNotificationIdentifier {
                NotificationService.shared.cancelReminder(identifier: existingNotificationIdentifier)
                item.notificationIdentifier = nil
            }

            try PurchaseItemService(context: modelContext).updateItem(
                item,
                title: title,
                priceMinorUnits: moneyFormatter.parseToMinorUnits(priceInput),
                currencyCode: currencyCode,
                waitOption: selectedWaitOption,
                updatesWaitWindow: shouldUpdateWaitWindow,
                reminderTime: remindersEnabled ? reminderTime : nil,
                note: note,
                productURLString: productLink,
                imageFileNames: updatedImageFileNames,
                motivationTags: orderedMotivationTags()
            )

            imageAttachmentService.deleteImages(named: removedImageFileNames)

            if item.status == .waiting && remindersEnabled {
                let notificationsAllowed = await NotificationService.shared.requestPermissionIfNeeded()

                if notificationsAllowed {
                    let identifier = try await NotificationService.shared.scheduleReminder(for: item)
                    item.notificationIdentifier = identifier
                    try modelContext.save()
                }
            } else {
                try modelContext.save()
            }

            isSaving = false
            onSaved()
            dismiss()
        } catch {
            imageAttachmentService.deleteImages(named: addedImageFileNames)
            isSaving = false
            formError = (error as? LocalizedError)?.errorDescription ?? "Couldn't save this item."
        }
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

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TagList: View {
    let tags: [String]

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 112), spacing: AppSpacing.sm)],
            alignment: .leading,
            spacing: AppSpacing.sm
        ) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xs)
                    .foregroundStyle(AppTheme.accent)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppTheme.accent.opacity(0.14))
                    )
            }
        }
    }
}

private struct ImageAttachmentStrip: View {
    let fileNames: [String]

    private let imageAttachmentService = ImageAttachmentService()

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(fileNames, id: \.self) { fileName in
                    if let image = imageAttachmentService.image(named: fileName) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 112, height: 112)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        }
    }
}

private struct EditableImageStrip: View {
    let fileNames: [String]
    let onRemove: (String) -> Void

    private let imageAttachmentService = ImageAttachmentService()

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(fileNames, id: \.self) { fileName in
                    if let image = imageAttachmentService.image(named: fileName) {
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 88, height: 88)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                            Button {
                                onRemove(fileName)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 26, height: 26)
                                    .foregroundStyle(.white)
                                    .background(Circle().fill(Color.black.opacity(0.62)))
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                            .accessibilityLabel("Remove image")
                        }
                    }
                }
            }
        }
    }
}
