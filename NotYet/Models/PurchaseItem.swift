import Foundation
import SwiftData

enum MotivationTag: String, Codable, CaseIterable, Identifiable {
    case justWantIt
    case excited
    case fomo
    case discount
    case replacement
    case gift
    case workNeed

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .justWantIt:
            return "Just want it"
        case .excited:
            return "Excited"
        case .fomo:
            return "FOMO"
        case .discount:
            return "Discount"
        case .replacement:
            return "Replacement"
        case .gift:
            return "Gift"
        case .workNeed:
            return "Work need"
        }
    }
}

@Model
final class PurchaseItem: Identifiable {
    @Attribute(.unique) var id: UUID
    var title: String
    var priceMinorUnits: Int?
    var currencyCode: String
    var statusRawValue: String
    var waitOptionRawValue: String
    var createdAt: Date
    var readyAt: Date
    var decidedAt: Date?
    var notificationIdentifier: String?

    var note: String?
    var productURLString: String?
    var imageFileNamesRawValue: String?
    var motivationTagsRawValue: String?
    var decisionNote: String?

    init(
        id: UUID = UUID(),
        title: String,
        priceMinorUnits: Int?,
        currencyCode: String = "EUR",
        status: PurchaseStatus = .waiting,
        waitOption: WaitOption,
        createdAt: Date = Date(),
        readyAt: Date,
        decidedAt: Date? = nil,
        notificationIdentifier: String? = nil,
        note: String? = nil,
        productURLString: String? = nil,
        imageFileNames: [String] = [],
        motivationTags: [MotivationTag] = [],
        decisionNote: String? = nil
    ) {
        self.id = id
        self.title = title
        self.priceMinorUnits = priceMinorUnits
        self.currencyCode = currencyCode
        self.statusRawValue = status.rawValue
        self.waitOptionRawValue = waitOption.rawValue
        self.createdAt = createdAt
        self.readyAt = readyAt
        self.decidedAt = decidedAt
        self.notificationIdentifier = notificationIdentifier
        self.note = note
        self.productURLString = productURLString
        self.imageFileNamesRawValue = Self.encodeStrings(imageFileNames)
        self.motivationTagsRawValue = Self.encodeStrings(motivationTags.map(\.rawValue))
        self.decisionNote = decisionNote
    }

    var status: PurchaseStatus {
        get { PurchaseStatus(rawValue: statusRawValue) ?? .waiting }
        set { statusRawValue = newValue.rawValue }
    }

    var waitOption: WaitOption {
        get { WaitOption(rawValue: waitOptionRawValue) ?? .fiveDays }
        set { waitOptionRawValue = newValue.rawValue }
    }

    var imageFileNames: [String] {
        get { Self.decodeStrings(imageFileNamesRawValue) }
        set { imageFileNamesRawValue = Self.encodeStrings(newValue) }
    }

    var motivationTags: [MotivationTag] {
        get {
            Self.decodeStrings(motivationTagsRawValue).compactMap(MotivationTag.init(rawValue:))
        }
        set {
            motivationTagsRawValue = Self.encodeStrings(newValue.map(\.rawValue))
        }
    }

    private static func encodeStrings(_ values: [String]) -> String {
        guard let data = try? JSONEncoder().encode(values),
              let encoded = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }

        return encoded
    }

    private static func decodeStrings(_ value: String?) -> [String] {
        guard let value else { return [] }
        guard let data = value.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data)
        else {
            return []
        }

        return decoded
    }
}
