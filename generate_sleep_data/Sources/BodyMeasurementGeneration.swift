/// Purpose:
/// Pure generation rules for synthetic body-temperature and body-weight data.
///
/// Responsibilities:
/// Expand editable daily range requests into ordered, dated measurements with
/// deterministic natural variation for the HealthKit persistence layer.
///
/// Inputs and Outputs:
/// Inputs are the last date, sample time, day count, and a baseline temperature
/// or weight. Outputs are one `BodyTemperatureDaySample` or `WeightDaySample`
/// per day in chronological order.
///
/// Non-Goals:
/// This file does not import HealthKit, request permissions, render UI, or
/// generate Apple sleeping wrist temperature because that HealthKit type is
/// read-only for third-party apps.
import Foundation

struct BodyTemperatureDaySample: Equatable {
    let date: Date
    let degreesCelsius: Double
}

struct BodyTemperatureGenerationRequest: Equatable {
    var endDate: Date
    var sampleTime: Date
    var days: Int
    var baselineDegreesCelsius: Double

    func makeSamples(calendar: Calendar = .current) -> [BodyTemperatureDaySample] {
        guard days > 0, baselineDegreesCelsius > 0 else {
            return []
        }

        let endDay = calendar.startOfDay(for: endDate)
        return (0..<days)
            .compactMap { offset -> BodyTemperatureDaySample? in
                guard let day = calendar.date(byAdding: .day, value: -offset, to: endDay) else {
                    return nil
                }

                let seed = MockVariation.daySeed(for: day, calendar: calendar)
                let drift = MockVariation.smoothNoise(Double(seed) / 9 + 610) * 0.12
                let jitter = MockVariation.signedNoise(seed &* 47 &+ 23) * 0.06
                let value = min(42, max(34, baselineDegreesCelsius + drift + jitter))

                return BodyTemperatureDaySample(
                    date: calendar.combineMeasurementDate(date: day, withTimeFrom: sampleTime),
                    degreesCelsius: (value * 10).rounded() / 10
                )
            }
            .sorted { $0.date < $1.date }
    }

    static func `default`(
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> BodyTemperatureGenerationRequest {
        BodyTemperatureGenerationRequest(
            endDate: calendar.startOfDay(for: now),
            sampleTime: now,
            days: 365,
            baselineDegreesCelsius: 36.6
        )
    }
}

struct WeightDaySample: Equatable {
    let date: Date
    let kilograms: Double
}

struct WeightGenerationRequest: Equatable {
    var endDate: Date
    var sampleTime: Date
    var days: Int
    var baselineKilograms: Double

    func makeSamples(calendar: Calendar = .current) -> [WeightDaySample] {
        guard days > 0, baselineKilograms > 0 else {
            return []
        }

        let endDay = calendar.startOfDay(for: endDate)
        return (0..<days)
            .compactMap { offset -> WeightDaySample? in
                guard let day = calendar.date(byAdding: .day, value: -offset, to: endDay) else {
                    return nil
                }

                let seed = MockVariation.daySeed(for: day, calendar: calendar)
                let drift = MockVariation.smoothNoise(Double(seed) / 45 + 720) * 1.1
                let jitter = MockVariation.signedNoise(seed &* 53 &+ 29) * 0.18
                let value = max(1, baselineKilograms + drift + jitter)

                return WeightDaySample(
                    date: calendar.combineMeasurementDate(date: day, withTimeFrom: sampleTime),
                    kilograms: (value * 10).rounded() / 10
                )
            }
            .sorted { $0.date < $1.date }
    }

    static func `default`(
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> WeightGenerationRequest {
        WeightGenerationRequest(
            endDate: calendar.startOfDay(for: now),
            sampleTime: now,
            days: 365,
            baselineKilograms: 65
        )
    }
}

enum BodyMeasurementPreset: String, CaseIterable, Identifiable {
    case lastWeek
    case lastMonth
    case lastYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lastWeek:
            return "最近 1 周"
        case .lastMonth:
            return "最近 1 个月"
        case .lastYear:
            return "一键 mock 1 年"
        }
    }

    var subtitle: String {
        switch self {
        case .lastWeek:
            return "最近 7 天，每天 1 条并带自然波动"
        case .lastMonth:
            return "最近 30 天，生成连续的每日趋势"
        case .lastYear:
            return "最近 365 天，一次性补满整年趋势"
        }
    }

    var days: Int {
        switch self {
        case .lastWeek:
            return 7
        case .lastMonth:
            return 30
        case .lastYear:
            return 365
        }
    }

    func apply(
        to request: inout BodyTemperatureGenerationRequest,
        calendar: Calendar = .current,
        now: Date = Date()
    ) {
        request.endDate = calendar.startOfDay(for: now)
        request.days = days
    }

    func apply(
        to request: inout WeightGenerationRequest,
        calendar: Calendar = .current,
        now: Date = Date()
    ) {
        request.endDate = calendar.startOfDay(for: now)
        request.days = days
    }
}

private extension Calendar {
    func combineMeasurementDate(date: Date, withTimeFrom time: Date) -> Date {
        let timeComponents = dateComponents([.hour, .minute, .second], from: time)
        return self.date(
            bySettingHour: timeComponents.hour ?? 0,
            minute: timeComponents.minute ?? 0,
            second: timeComponents.second ?? 0,
            of: date
        ) ?? date
    }
}
