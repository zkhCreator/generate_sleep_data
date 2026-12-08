/// Purpose:
/// Convert the supported history lengths into counts of local calendar days.
///
/// Responsibilities:
/// Count days from the previous Gregorian anniversary through the selected
/// last day, excluding the anniversary itself and including the last day.
///
/// Non-Goals:
/// This file does not choose a module's last day, generate samples, or render UI.
import Foundation

enum GenerationYears: Int, CaseIterable {
    case one = 1
    case two = 2
    case three = 3

    static let maximumDays = 1_096

    func dayCount(endingOn endDate: Date, calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone

        guard let anniversary = gregorian.date(byAdding: .year, value: -rawValue, to: endDate),
              let firstOrdinal = gregorian.ordinality(of: .day, in: .era, for: anniversary),
              let lastOrdinal = gregorian.ordinality(of: .day, in: .era, for: endDate),
              lastOrdinal > firstOrdinal else {
            return 365 * rawValue
        }

        return lastOrdinal - firstOrdinal
    }
}
