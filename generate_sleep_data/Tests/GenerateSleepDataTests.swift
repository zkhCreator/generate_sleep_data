/// Purpose:
/// Unit tests for the pure generation rules behind synthetic Health data writes.
///
/// Responsibilities:
/// Verify date expansion, value variation, interval consistency, and default
/// heuristics without talking to HealthKit or SwiftUI.
///
/// Non-Goals:
/// These tests do not validate entitlements, permissions, or real Health writes.
import Foundation
import XCTest
@testable import generate_sleep_data

final class GenerateSleepDataTests: XCTestCase {
    func test_yearRangesIncludeLeapDays() {
        let endDate = makeDate(year: 2026, month: 2, day: 28, hour: 19, minute: 0)

        XCTAssertEqual(GenerationYears.allCases.map { $0.dayCount(endingOn: endDate, calendar: calendar) }, [365, 731, 1_096])

        let leapDay = makeDate(year: 2024, month: 2, day: 29, hour: 0, minute: 0)
        XCTAssertEqual(GenerationYears.one.dayCount(endingOn: leapDay, calendar: calendar), 366)
    }

    func test_threeYearRequestsExpandThroughBothEndsOfTheRange() throws {
        let endDate = makeDate(year: 2026, month: 2, day: 28, hour: 23, minute: 0)
        let firstDay = makeDate(year: 2023, month: 3, day: 1, hour: 0, minute: 0)
        let dayCount = GenerationYears.three.dayCount(endingOn: endDate, calendar: calendar)
        XCTAssertEqual(dayCount, GenerationYears.maximumDays)

        var sleep = SleepGenerationRequest.default(calendar: calendar, now: endDate)
        sleep.nights = dayCount
        let sessions = sleep.makeSessions(calendar: calendar)
        XCTAssertEqual(sessions.count, dayCount)
        XCTAssertEqual(calendar.startOfDay(for: try XCTUnwrap(sessions.first).bedtime), firstDay)
        XCTAssertEqual(calendar.startOfDay(for: try XCTUnwrap(sessions.last).bedtime), calendar.startOfDay(for: endDate))

        var water = WaterGenerationRequest.default(calendar: calendar, now: endDate)
        water.days = dayCount
        let samples = water.makeSamples(calendar: calendar)
        XCTAssertEqual(samples.count, dayCount)
        XCTAssertEqual(calendar.startOfDay(for: try XCTUnwrap(samples.first).date), firstDay)
        XCTAssertEqual(calendar.startOfDay(for: try XCTUnwrap(samples.last).date), calendar.startOfDay(for: endDate))
        XCTAssertEqual(water.dateRange(calendar: calendar)?.start, firstDay)
    }

    func test_makeSessions_buildsOrderedNightlySessionsWithStages() throws {
        let request = SleepGenerationRequest(
            sleepDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            bedtimeTime: makeDate(year: 2020, month: 1, day: 1, hour: 23, minute: 0),
            nights: 3,
            sleepDurationMinutes: 8 * 60,
            sleepLatencyMinutes: 15,
            overnightAwakeMinutes: 20
        )

        let sessions = request.makeSessions(calendar: calendar)

        XCTAssertEqual(sessions.count, 3)
        let firstSession = try XCTUnwrap(sessions.first)
        let lastSession = try XCTUnwrap(sessions.last)

        // Bedtimes fluctuate up to ±30 minutes around the requested 23:00 anchor.
        XCTAssertEqual(
            firstSession.bedtime.timeIntervalSince(makeDate(year: 2026, month: 4, day: 9, hour: 23, minute: 0)),
            0,
            accuracy: 30 * 60
        )
        XCTAssertEqual(
            lastSession.bedtime.timeIntervalSince(makeDate(year: 2026, month: 4, day: 11, hour: 23, minute: 0)),
            0,
            accuracy: 30 * 60
        )
        XCTAssertLessThan(firstSession.bedtime, lastSession.bedtime)
        XCTAssertGreaterThan(firstSession.wakeTime, firstSession.bedtime)

        XCTAssertGreaterThan(firstSession.totalMinutes(for: .awake), 0)
        XCTAssertGreaterThan(firstSession.totalMinutes(for: .core), 0)
        XCTAssertGreaterThan(firstSession.totalMinutes(for: .deep), 0)
        XCTAssertGreaterThan(firstSession.totalMinutes(for: .rem), 0)
        XCTAssertEqual(Set(firstSession.stageSegments.map(\.stage)), Set(SleepStage.allCases))
        // The staged segments always tile the whole in-bed interval exactly.
        XCTAssertEqual(
            firstSession.stageSegments.reduce(0) { $0 + $1.minutes },
            Int(firstSession.inBedInterval.duration / 60)
        )
        XCTAssertEqual(firstSession.sampleCount, firstSession.stageSegments.count + 1)

        for (previous, current) in zip(firstSession.stageSegments, firstSession.stageSegments.dropFirst()) {
            XCTAssertEqual(previous.interval.end, current.interval.start)
        }
    }

    func test_makeSessions_variesNightToNight() {
        let request = SleepGenerationRequest(
            sleepDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            bedtimeTime: makeDate(year: 2020, month: 1, day: 1, hour: 23, minute: 0),
            nights: 30,
            sleepDurationMinutes: 8 * 60,
            sleepLatencyMinutes: 15,
            overnightAwakeMinutes: 20
        )

        let durations = Set(request.makeSessions(calendar: calendar).map { Int($0.inBedInterval.duration / 60) })
        // Nights should not all be identical copies.
        XCTAssertGreaterThan(durations.count, 1)
    }

    func test_defaultRequest_usesMostRecentElevenPmBeforeNow() {
        let morningNow = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)
        let lateNightNow = makeDate(year: 2026, month: 4, day: 11, hour: 23, minute: 30)

        let morningRequest = SleepGenerationRequest.default(calendar: calendar, now: morningNow)
        let lateNightRequest = SleepGenerationRequest.default(calendar: calendar, now: lateNightNow)

        XCTAssertEqual(morningRequest.sleepDate, makeDate(year: 2026, month: 4, day: 10, hour: 0, minute: 0))
        XCTAssertEqual(lateNightRequest.sleepDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(hour(from: morningRequest.bedtimeTime), 23)
        XCTAssertEqual(minute(from: morningRequest.bedtimeTime), 0)
        XCTAssertEqual(hour(from: lateNightRequest.bedtimeTime), 23)
        XCTAssertEqual(minute(from: lateNightRequest.bedtimeTime), 0)
    }

    func test_selectedSleepDate_isCombinedWithChosenBedtimeTime() throws {
        let request = SleepGenerationRequest(
            sleepDate: makeDate(year: 2026, month: 4, day: 15, hour: 0, minute: 0),
            bedtimeTime: makeDate(year: 1999, month: 1, day: 1, hour: 22, minute: 30),
            nights: 1,
            sleepDurationMinutes: 6 * 60,
            sleepLatencyMinutes: 10,
            overnightAwakeMinutes: 15
        )

        let session = try XCTUnwrap(request.makeSessions(calendar: calendar).first)

        // Combined with the chosen 22:30 time, then varied by at most ±30 minutes.
        XCTAssertEqual(
            session.bedtime.timeIntervalSince(makeDate(year: 2026, month: 4, day: 15, hour: 22, minute: 30)),
            0,
            accuracy: 30 * 60
        )
    }

    func test_defaultHRVRequest_anchorsToToday() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)

        let request = HRVWriteRequest.default(calendar: calendar, now: now)

        XCTAssertEqual(request.recordDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(hour(from: request.sampleTime), 9)
        XCTAssertEqual(minute(from: request.sampleTime), 30)
        XCTAssertEqual(request.preset, .tooLow)
        XCTAssertEqual(request.valueMilliseconds, 12)
    }

    func test_hrvRequest_buildsTodaySampleDateFromSelectedTime() {
        let request = HRVWriteRequest(
            recordDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            sampleTime: makeDate(year: 1999, month: 1, day: 1, hour: 8, minute: 45),
            preset: .tooHigh
        )

        XCTAssertEqual(
            request.sampleDate(calendar: calendar),
            makeDate(year: 2026, month: 4, day: 11, hour: 8, minute: 45)
        )
        XCTAssertEqual(request.valueMilliseconds, 82)
    }

    func test_defaultWorkoutRequest_coversOneYearFourDaysPerWeek() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)

        let request = WorkoutGenerationRequest.default(calendar: calendar, now: now)

        XCTAssertEqual(request.endDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(request.days, 365)
        XCTAssertEqual(request.workoutsPerWeek, 4)
        XCTAssertEqual(request.workoutsPerDay, 1)

        let sessions = request.makeSessions(calendar: calendar)
        // 365 days at 4 active weekdays per week ≈ 208 sessions; allow slack for edges.
        XCTAssertGreaterThan(sessions.count, 190)
        XCTAssertLessThan(sessions.count, 220)
    }

    func test_workoutMakeSessions_isOrderedAndRespectsActiveWeekdays() throws {
        let request = WorkoutGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 28,
            workoutsPerWeek: 4
        )

        let sessions = request.makeSessions(calendar: calendar)
        let activeWeekdays = WorkoutGenerationRequest.activeWeekdays(perWeek: 4)

        XCTAssertFalse(sessions.isEmpty)
        // 4 sessions per week over 4 weeks.
        XCTAssertEqual(sessions.count, 16)

        let windowStart = makeDate(year: 2026, month: 3, day: 15, hour: 0, minute: 0)
        for (previous, current) in zip(sessions, sessions.dropFirst()) {
            XCTAssertLessThanOrEqual(previous.start, current.start)
        }

        for session in sessions {
            XCTAssertGreaterThanOrEqual(session.start, windowStart)
            XCTAssertTrue(activeWeekdays.contains(calendar.component(.weekday, from: session.start)))
            XCTAssertGreaterThanOrEqual(session.durationMinutes, 10)
            XCTAssertGreaterThan(session.kilocalories, 0)
            if session.kind.distanceKind == nil {
                XCTAssertNil(session.distanceMeters)
            } else {
                XCTAssertNotNil(session.distanceMeters)
            }
        }
    }

    func test_workoutMakeSessions_zeroFrequencyProducesNothing() {
        let request = WorkoutGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 30,
            workoutsPerWeek: 0
        )

        XCTAssertTrue(request.makeSessions(calendar: calendar).isEmpty)
    }

    func test_workoutMakeSessions_multipleWorkoutsRespectDailyAndWeeklyFrequency() {
        for perWeek in 1...7 {
            for perDay in WorkoutGenerationRequest.workoutsPerDayRange {
                let request = WorkoutGenerationRequest(
                    endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
                    days: 28,
                    workoutsPerWeek: perWeek,
                    workoutsPerDay: perDay
                )

                let sessions = request.makeSessions(calendar: calendar)
                let days = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.start) }
                let activeWeekdays = WorkoutGenerationRequest.activeWeekdays(perWeek: perWeek)

                XCTAssertEqual(sessions.count, 4 * perWeek * perDay)
                XCTAssertEqual(days.count, 4 * perWeek)
                XCTAssertEqual(sessions, request.makeSessions(calendar: calendar))
                for (day, dailySessions) in days {
                    XCTAssertTrue(activeWeekdays.contains(calendar.component(.weekday, from: day)))
                    XCTAssertEqual(dailySessions.count, perDay)
                    XCTAssertEqual(Set(dailySessions.map(\.kind)).count, perDay)
                    for session in dailySessions {
                        XCTAssertGreaterThan(session.end, session.start)
                        XCTAssertTrue(calendar.isDate(session.start, inSameDayAs: session.end))
                        XCTAssertGreaterThan(session.kilocalories, 0)
                    }
                }
                for (previous, current) in zip(sessions, sessions.dropFirst()) {
                    XCTAssertLessThanOrEqual(previous.end, current.start)
                }
            }
        }
    }

    func test_workoutMakeSessions_maximumDailyFrequencyStaysWithinDayAcrossDaylightSaving() {
        var calendar = self.calendar
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let request = WorkoutGenerationRequest(
            endDate: makeDate(year: 2026, month: 11, day: 13, hour: 12, minute: 0),
            days: 365,
            workoutsPerWeek: 7,
            workoutsPerDay: 5
        )

        let sessions = request.makeSessions(calendar: calendar)
        let days = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.start) }

        XCTAssertEqual(sessions.count, 365 * 5)
        XCTAssertEqual(days.count, 365)
        XCTAssertTrue(days.values.allSatisfy { $0.count == 5 })
        for session in sessions {
            XCTAssertTrue(calendar.isDate(session.start, inSameDayAs: session.end))
        }
        for (previous, current) in zip(sessions, sessions.dropFirst()) {
            XCTAssertLessThanOrEqual(previous.end, current.start)
        }
    }

    func test_workoutMakeSessions_invalidDailyFrequencyProducesNothing() {
        var request = WorkoutGenerationRequest.default(calendar: calendar)

        for perDay in [-1, 0, 6] {
            request.workoutsPerDay = perDay
            XCTAssertTrue(request.makeSessions(calendar: calendar).isEmpty)
        }
    }

    func test_workoutPresets_preserveSelectedDailyFrequency() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)
        for preset in WorkoutPreset.allCases {
            var request = WorkoutGenerationRequest.default(calendar: calendar, now: now)
            request.workoutsPerDay = 3
            request.workoutsPerWeek = 7

            preset.apply(to: &request, calendar: calendar, now: now)

            XCTAssertEqual(request.days, preset.days)
            XCTAssertEqual(request.workoutsPerWeek, 4)
            XCTAssertEqual(request.workoutsPerDay, 3)
        }
    }

    func test_hrvMakeSamples_buildsOneOrderedSamplePerDayWithVariation() throws {
        let request = HRVWriteRequest(
            recordDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            sampleTime: makeDate(year: 1999, month: 1, day: 1, hour: 8, minute: 45),
            preset: .tooHigh,
            days: 30
        )

        let samples = request.makeSamples(calendar: calendar)

        XCTAssertEqual(samples.count, 30)
        let last = try XCTUnwrap(samples.last)
        XCTAssertEqual(last.date, makeDate(year: 2026, month: 4, day: 11, hour: 8, minute: 45))

        for (previous, current) in zip(samples, samples.dropFirst()) {
            XCTAssertLessThan(previous.date, current.date)
        }

        // Every reading stays within a plausible band: drift + jitter can reach
        // about 1.4× the level's typical swing on a peak day.
        for sample in samples {
            XCTAssertEqual(sample.valueMilliseconds, 82, accuracy: HRVPreset.tooHigh.variationMilliseconds * 1.5)
        }

        // The readings should be lively, not a flat line jittering by ±1.
        XCTAssertGreaterThan(Set(samples.map(\.valueMilliseconds)).count, 8)
    }

    func test_hrvMakeSamples_singleDayMatchesTodaySampleDate() throws {
        let request = HRVWriteRequest(
            recordDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            sampleTime: makeDate(year: 1999, month: 1, day: 1, hour: 8, minute: 45),
            preset: .tooLow
        )

        let samples = request.makeSamples(calendar: calendar)

        XCTAssertEqual(samples.count, 1)
        let only = try XCTUnwrap(samples.first)
        XCTAssertEqual(only.date, request.sampleDate(calendar: calendar))
    }

    func test_defaultStepRequest_coversOneYearAtEightThousandSteps() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)

        let request = StepGenerationRequest.default(calendar: calendar, now: now)

        XCTAssertEqual(request.endDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(request.days, 365)
        XCTAssertEqual(request.averageStepsPerDay, 8000)

        let sessions = request.makeSessions(calendar: calendar)
        XCTAssertEqual(sessions.count, 365)
    }

    func test_stepMakeSessions_dailyTotalMatchesAverageWithWeekendBumpAndHourlySplit() throws {
        let request = StepGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 1,
            averageStepsPerDay: 8000
        )

        let session = try XCTUnwrap(request.makeSessions(calendar: calendar).first)

        // 2026-04-11 is a Saturday: base 8000 + 1500 weekend bump + daily noise (±2500).
        XCTAssertGreaterThanOrEqual(session.totalSteps, 8000 + 1500 - 2500)
        XCTAssertLessThanOrEqual(session.totalSteps, 8000 + 1500 + 2500)
        XCTAssertEqual(session.date, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))

        // Hourly samples are contiguous and non-overlapping within waking hours.
        for (previous, current) in zip(session.samples, session.samples.dropFirst()) {
            XCTAssertLessThanOrEqual(previous.interval.end, current.interval.start)
            XCTAssertGreaterThan(current.steps, 0)
        }

        let firstStart = try XCTUnwrap(session.samples.first?.interval.start)
        XCTAssertEqual(firstStart, makeDate(year: 2026, month: 4, day: 11, hour: 8, minute: 0))
    }

    func test_stepMakeSessions_zeroAverageProducesNothing() {
        let request = StepGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 30,
            averageStepsPerDay: 0
        )

        XCTAssertTrue(request.makeSessions(calendar: calendar).isEmpty)
    }

    func test_defaultBMRRequest_coversOneYearAtFifteenHundredKilocalories() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)

        let request = BMRGenerationRequest.default(calendar: calendar, now: now)

        XCTAssertEqual(request.endDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(request.days, 365)
        XCTAssertEqual(request.averageKilocaloriesPerDay, 1500)
        XCTAssertEqual(request.makeSamples(calendar: calendar).count, 365)
    }

    func test_bmrMakeSamples_buildsOrderedFullDayIntervalsWithSmallVariation() throws {
        let request = BMRGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 30,
            averageKilocaloriesPerDay: 1500
        )

        let samples = request.makeSamples(calendar: calendar)

        XCTAssertEqual(samples.count, 30)
        let first = try XCTUnwrap(samples.first)
        let last = try XCTUnwrap(samples.last)
        XCTAssertEqual(first.interval.start, makeDate(year: 2026, month: 3, day: 13, hour: 0, minute: 0))
        XCTAssertEqual(last.interval.start, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(last.interval.end, makeDate(year: 2026, month: 4, day: 12, hour: 0, minute: 0))

        for (previous, current) in zip(samples, samples.dropFirst()) {
            XCTAssertEqual(previous.interval.end, current.interval.start)
        }
        for sample in samples {
            XCTAssertEqual(sample.interval.duration, 24 * 60 * 60)
            XCTAssertEqual(sample.kilocalories, 1500, accuracy: 30)
        }
        XCTAssertGreaterThan(Set(samples.map(\.kilocalories)).count, 5)
    }

    func test_bmrMakeSamples_zeroBaselineProducesNothing() {
        let request = BMRGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 30,
            averageKilocaloriesPerDay: 0
        )

        XCTAssertTrue(request.makeSamples(calendar: calendar).isEmpty)
    }

    func test_defaultMenstrualRequest_coversOneYearOfRegularCycles() {
        let now = makeDate(year: 2026, month: 4, day: 11, hour: 9, minute: 30)

        let request = MenstrualGenerationRequest.default(calendar: calendar, now: now)

        XCTAssertEqual(request.endDate, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        XCTAssertEqual(request.days, 365)
        XCTAssertEqual(request.cycleLength, 28)
        XCTAssertEqual(request.periodLength, 5)

        let samples = request.makeSamples(calendar: calendar)
        let cycleStarts = samples.filter(\.isCycleStart).count
        // ~365 / 28 ≈ 13 cycles, each contributing ~5 flow days.
        XCTAssertGreaterThan(cycleStarts, 10)
        XCTAssertLessThan(cycleStarts, 16)
        XCTAssertGreaterThan(samples.count, cycleStarts)
    }

    func test_menstrualMakeSamples_isOrderedNonOverlappingAndMarksCycleStarts() throws {
        let request = MenstrualGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 84,
            cycleLength: 28,
            periodLength: 5
        )

        let samples = request.makeSamples(calendar: calendar)
        XCTAssertFalse(samples.isEmpty)
        XCTAssertGreaterThan(samples.filter(\.isCycleStart).count, 1)

        let windowStart = makeDate(year: 2026, month: 1, day: 18, hour: 0, minute: 0)
        for sample in samples {
            XCTAssertGreaterThanOrEqual(sample.date, windowStart)
            XCTAssertLessThanOrEqual(sample.date, makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0))
        }

        // Days are strictly increasing (one record per day, no overlap).
        for (previous, current) in zip(samples, samples.dropFirst()) {
            XCTAssertLessThan(previous.date, current.date)
        }

        // The first day of every period is the one flagged as a cycle start.
        for sample in samples where sample.isCycleStart {
            XCTAssertEqual(sample.flow, .medium)
        }
    }

    func test_menstrualMakeSamples_invalidConfigProducesNothing() {
        let request = MenstrualGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            days: 90,
            cycleLength: 4,
            periodLength: 5
        )

        XCTAssertTrue(request.makeSamples(calendar: calendar).isEmpty)
    }

    func test_bodyTemperatureMakeSamples_buildsOrderedDailyCelsiusReadings() throws {
        let request = BodyTemperatureGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            sampleTime: makeDate(year: 1999, month: 1, day: 1, hour: 7, minute: 15),
            days: 30,
            baselineDegreesCelsius: 36.6
        )

        let samples = request.makeSamples(calendar: calendar)

        XCTAssertEqual(samples.count, 30)
        XCTAssertEqual(try XCTUnwrap(samples.first).date, makeDate(year: 2026, month: 3, day: 13, hour: 7, minute: 15))
        XCTAssertEqual(try XCTUnwrap(samples.last).date, makeDate(year: 2026, month: 4, day: 11, hour: 7, minute: 15))
        XCTAssertTrue(samples.allSatisfy { (34...42).contains($0.degreesCelsius) })
        XCTAssertGreaterThan(Set(samples.map(\.degreesCelsius)).count, 1)
    }

    func test_weightMakeSamples_buildsOrderedDailyKilogramReadings() throws {
        let request = WeightGenerationRequest(
            endDate: makeDate(year: 2026, month: 4, day: 11, hour: 0, minute: 0),
            sampleTime: makeDate(year: 1999, month: 1, day: 1, hour: 8, minute: 30),
            days: 30,
            baselineKilograms: 65
        )

        let samples = request.makeSamples(calendar: calendar)

        XCTAssertEqual(samples.count, 30)
        XCTAssertEqual(try XCTUnwrap(samples.first).date, makeDate(year: 2026, month: 3, day: 13, hour: 8, minute: 30))
        XCTAssertEqual(try XCTUnwrap(samples.last).date, makeDate(year: 2026, month: 4, day: 11, hour: 8, minute: 30))
        XCTAssertTrue(samples.allSatisfy { $0.kilograms > 0 })
        XCTAssertGreaterThan(Set(samples.map(\.kilograms)).count, 1)
    }

    func test_bodyMeasurementInvalidRequestsProduceNoSamples() {
        var temperature = BodyTemperatureGenerationRequest.default(calendar: calendar)
        temperature.days = 0
        XCTAssertTrue(temperature.makeSamples(calendar: calendar).isEmpty)

        var weight = WeightGenerationRequest.default(calendar: calendar)
        weight.baselineKilograms = 0
        XCTAssertTrue(weight.makeSamples(calendar: calendar).isEmpty)
    }

    func test_waterSamplesStayWithinSelectedDaysAcrossDaylightSaving() throws {
        var calendar = self.calendar
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))

        func localDate(day: Int, hour: Int = 0, minute: Int = 0) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute)))
        }

        let request = WaterGenerationRequest(
            endDate: try localDate(day: 9, hour: 18),
            sampleTime: try localDate(day: 7, hour: 2, minute: 30),
            days: 3,
            milliliters: 350
        )
        let samples = request.makeSamples(calendar: calendar)
        let range = try XCTUnwrap(request.dateRange(calendar: calendar))

        XCTAssertEqual(samples.map { calendar.component(.day, from: $0.date) }, [7, 8, 9])
        XCTAssertEqual(samples.map(\.milliliters), [350, 350, 350])
        XCTAssertEqual(samples.first?.date, try localDate(day: 7, hour: 2, minute: 30))
        XCTAssertEqual(samples.last?.date, try localDate(day: 9, hour: 2, minute: 30))
        XCTAssertEqual(range.start, try localDate(day: 7))
        XCTAssertEqual(range.end, try localDate(day: 10))
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        let components = DateComponents(
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return calendar.date(from: components)!
    }

    private func hour(from date: Date) -> Int {
        calendar.dateComponents([.hour], from: date).hour ?? 0
    }

    private func minute(from date: Date) -> Int {
        calendar.dateComponents([.minute], from: date).minute ?? 0
    }
}
