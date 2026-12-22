import Foundation

/// A day of the week. Stored as its raw string (spine AD-13); `number` is the Gregorian weekday number
/// (1 = Sunday … 7 = Saturday).
nonisolated enum Weekday: String, Codable, CaseIterable, Sendable {
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday

    static let `default`: Weekday = .monday

    var number: Int {
        switch self {
        case .sunday: 1
        case .monday: 2
        case .tuesday: 3
        case .wednesday: 4
        case .thursday: 5
        case .friday: 6
        case .saturday: 7
        }
    }

    init?(number: Int) {
        guard let day = Weekday.allCases.first(where: { $0.number == number }) else { return nil }
        self = day
    }
}
