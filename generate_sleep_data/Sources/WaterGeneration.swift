/// Purpose:
/// Generate dated synthetic drinking-water records for the HealthKit adapter.
///
/// Responsibilities:
/// Expand a range of local calendar days into one record per day at the chosen
/// time and volume. Expose the same calendar range for scoped deletion.
///
/// Inputs and Outputs:
/// The last date, time of day, day count, and milliliters produce ordered water
/// samples and a date interval from the first day to the next day after the range.
///
/// Non-Goals:
/// This file does not recommend hydration amounts, render UI, or access HealthKit.
import Foundation

struct WaterSample: Equatable {
    let date: Date
    let milliliters: Int
}

struct WaterGenerationRequest: Equatable {
    var endDate: Date
    var sampleTime: Date
    var days: Int
    var milliliters: Int

    func dateRange(calendar: Calendar = .current) -> DateInterval? {
        guard days > 0,
              let lastDay = calendar.dateInterval(of: .day, for: endDate),
              let firstDay = calendar.date(byAdding: .day, value: 1 - days, to: lastDay.start) else {
            return nil
        }

        return DateInterval(start: calendar.startOfDay(for: firstDay), end: lastDay.end)
    }

    func makeSamples(calendar: Calendar = .current) -> [WaterSample] {
        guard milliliters > 0, let range = dateRange(calendar: calendar) else {
            return []
        }

        let hour = calendar.component(.hour, from: sampleTime)
        let minute = calendar.component(.minute, from: sampleTime)
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: range.start), day < range.end else {
                return nil
            }

            let time = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            // If the clock change pushes this time into the next day, keep the record on its intended day.
            let date = calendar.isDate(time, inSameDayAs: day) ? time : calendar.startOfDay(for: day)
            return WaterSample(date: date, milliliters: milliliters)
        }
    }

    static func `default`(calendar: Calendar = .current, now: Date = Date()) -> WaterGenerationRequest {
        WaterGenerationRequest(endDate: calendar.startOfDay(for: now), sampleTime: now, days: 1, milliliters: 250)
    }
}
