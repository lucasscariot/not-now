import Foundation

enum WaitOption: String, Codable, CaseIterable, Identifiable {
    case twentyFourHours
    case fiveDays
    case sevenDays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .twentyFourHours:
            return "24h"
        case .fiveDays:
            return "5d"
        case .sevenDays:
            return "7d"
        }
    }

    var subtitle: String {
        switch self {
        case .twentyFourHours:
            return "Tomorrow"
        case .fiveDays:
            return "This week"
        case .sevenDays:
            return "Next week"
        }
    }

    var durationCopy: String {
        switch self {
        case .twentyFourHours:
            return "24 hours"
        case .fiveDays:
            return "5 days"
        case .sevenDays:
            return "7 days"
        }
    }

    var timeInterval: TimeInterval {
        switch self {
        case .twentyFourHours:
            return 24 * 60 * 60
        case .fiveDays:
            return 5 * 24 * 60 * 60
        case .sevenDays:
            return 7 * 24 * 60 * 60
        }
    }

    func readyDate(from date: Date) -> Date {
        date.addingTimeInterval(timeInterval)
    }
}
