import Foundation
import UserNotifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    @MainActor var notificationTapHandler: ((UUID?) -> Void)?

    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        super.init()
        center.delegate = self
    }

    func requestPermissionIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    func scheduleReminder(for item: PurchaseItem) async throws -> String {
        let identifier = item.notificationIdentifier ?? item.id.uuidString
        let content = UNMutableNotificationContent()
        content.title = "Still want to buy this?"
        content.body = "Your cooldown is over for \"\(item.title)\". Time to decide."
        content.sound = .default
        content.userInfo = ["purchaseItemID": item.id.uuidString]

        let dateComponents = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: item.readyAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        try await center.add(request)
        return identifier
    }

    func cancelReminder(identifier: String) {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let itemIDString = response.notification.request.content.userInfo["purchaseItemID"] as? String
        let itemID = itemIDString.flatMap(UUID.init(uuidString:))

        Task { @MainActor in
            self.notificationTapHandler?(itemID)
            completionHandler()
        }
    }
}
