import Foundation
import SwiftData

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
}
