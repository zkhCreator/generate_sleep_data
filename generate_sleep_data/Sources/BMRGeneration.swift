/// Purpose:
/// Pure date-generation rules for a batch of synthetic daily basal metabolic
/// rate (BMR) energy records.
///
/// Responsibilities:
/// Turn a compact batch request (how many days back, average daily BMR) into
/// concrete full-day energy intervals with small, deterministic variation so
/// the HealthKit layer can stay focused on persistence.
///
/// Inputs and Outputs:
/// Inputs are the end date, the number of days to cover, and the average BMR in
/// kilocalories per day. Output is an ordered array of `BMRDaySample` values
/// whose intervals never overlap.
///
/// Non-Goals:
/// This file does not estimate BMR from body measurements, request permissions,
/// import HealthKit, or render UI.
import Foundation

struct BMRDaySample: Equatable {
    let interval: DateInterval
    let kilocalories: Double
}

struct BMRGenerationRequest: Equatable {
    var endDate: Date
    var days: Int
    var averageKilocaloriesPerDay: Int

    func makeSamples(calendar: Calendar = .current) -> [BMRDaySample] {
        guard days > 0, averageKilocaloriesPerDay > 0 else {
            return []
        }

        let endDay = calendar.startOfDay(for: endDate)
        return (0..<days)
            .compactMap { offset -> BMRDaySample? in
                guard let day = calendar.date(byAdding: .day, value: -offset, to: endDay),
                      let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else {
                    return nil
                }

                let seed = MockVariation.daySeed(for: day, calendar: calendar)
                let drift = MockVariation.smoothNoise(Double(seed) / 30 + 450) * 0.012
                let jitter = MockVariation.signedNoise(seed &* 41 &+ 13) * 0.006
                let kilocalories = max(
                    500,
                    (Double(averageKilocaloriesPerDay) * (1 + drift + jitter)).rounded()
                )

                return BMRDaySample(
                    interval: DateInterval(start: day, end: nextDay),
                    kilocalories: kilocalories
                )
            }
            .sorted { $0.interval.start < $1.interval.start }
    }

    static func `default`(calendar: Calendar = .current, now: Date = Date()) -> BMRGenerationRequest {
        BMRGenerationRequest(
            endDate: calendar.startOfDay(for: now),
            days: 365,
            averageKilocaloriesPerDay: 1500
        )
    }
}

enum BMRPreset: String, CaseIterable, Identifiable {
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
            return "最近 7 天，每天 1 条，BMR 约 1500 千卡并轻微波动"
        case .lastMonth:
            return "最近 30 天，适合补一个月的基础能量趋势"
        case .lastYear:
            return "最近 365 天，一次性补满整年的基础能量趋势"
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
        to request: inout BMRGenerationRequest,
        calendar: Calendar = .current,
        now: Date = Date()
    ) {
        request.endDate = calendar.startOfDay(for: now)
        request.days = days
    }
}
