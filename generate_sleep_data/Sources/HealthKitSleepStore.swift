/// Purpose:
/// HealthKit adapter that writes synthetic samples into Apple Health.
///
/// Responsibilities:
/// Request per-mode or batched Health authorization, persist writable generated
/// samples, expose the read-only wrist-temperature permission boundary, print
/// outgoing payloads for debugging, and delete generated samples by module and
/// requested time range.
///
/// Inputs and Outputs:
/// Input is a mode-specific generation request or authorization action. Output
/// is a typed write/delete result describing the affected sample count, or an
/// error when HealthKit is unavailable or unauthorized.
///
/// Non-Goals:
/// This file does not own UI state, generation rules, or read back history. It
/// never attempts to write sleeping wrist temperature because Apple makes that
/// HealthKit type read-only.
import Foundation
import HealthKit

protocol HealthDataWriting: AnyObject {
    func authorizationStatus(for mode: HealthDataMode) -> HealthAuthorizationState
    func requestAuthorization(for mode: HealthDataMode) async throws -> HealthAuthorizationState
    func requestAuthorizationForAll() async throws
    func writeSleepData(for request: SleepGenerationRequest) async throws -> SleepWriteResult
    func writeHRVData(for request: HRVWriteRequest) async throws -> HRVWriteResult
    func writeRestingHeartRateData(for request: RestingHeartRateGenerationRequest) async throws -> RestingHeartRateWriteResult
    func writeBMRData(for request: BMRGenerationRequest) async throws -> BMRWriteResult
    func writeWorkoutData(for request: WorkoutGenerationRequest) async throws -> WorkoutWriteResult
    func writeStepData(for request: StepGenerationRequest) async throws -> StepWriteResult
    func writeMenstrualData(for request: MenstrualGenerationRequest) async throws -> MenstrualWriteResult
    func writeBodyTemperatureData(for request: BodyTemperatureGenerationRequest) async throws -> BodyTemperatureWriteResult
    func writeWeightData(for request: WeightGenerationRequest) async throws -> WeightWriteResult
    func writeWaterData(for request: WaterGenerationRequest) async throws -> WaterWriteResult
    func deleteGeneratedSleepData(for request: SleepGenerationRequest) async throws -> SleepDeleteResult
    func deleteGeneratedHRVData(for request: HRVWriteRequest) async throws -> HRVDeleteResult
    func deleteGeneratedRestingHeartRateData(for request: RestingHeartRateGenerationRequest) async throws -> RestingHeartRateDeleteResult
    func deleteGeneratedBMRData(for request: BMRGenerationRequest) async throws -> BMRDeleteResult
    func deleteGeneratedWorkoutData(for request: WorkoutGenerationRequest) async throws -> WorkoutDeleteResult
    func deleteGeneratedStepData(for request: StepGenerationRequest) async throws -> StepDeleteResult
    func deleteGeneratedMenstrualData(for request: MenstrualGenerationRequest) async throws -> MenstrualDeleteResult
    func deleteGeneratedBodyTemperatureData(for request: BodyTemperatureGenerationRequest) async throws -> BodyTemperatureDeleteResult
    func deleteGeneratedWeightData(for request: WeightGenerationRequest) async throws -> WeightDeleteResult
    func deleteGeneratedWaterData(for request: WaterGenerationRequest) async throws -> WaterDeleteResult
}

enum HealthAuthorizationState: Equatable {
    case unavailable
    case notDetermined
    case sharingDenied
    case sharingAuthorized
    case readOnly

    var isAuthorized: Bool {
        self == .sharingAuthorized
    }
}

struct SleepWriteResult: Equatable {
    let batchID: String
    let sessionCount: Int
    let sampleCount: Int
}

struct HRVWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let baselineMilliseconds: Double
    let firstDate: Date
    let lastDate: Date
}

struct HRVDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct RestingHeartRateWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let baselineBeatsPerMinute: Int
    let firstDate: Date
    let lastDate: Date
}

struct RestingHeartRateDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct BMRWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let baselineKilocaloriesPerDay: Int
    let totalKilocalories: Double
    let firstDate: Date
    let lastDate: Date
}

struct BMRDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct SleepDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct WorkoutWriteResult: Equatable {
    let batchID: String
    let workoutCount: Int
    let totalKilocalories: Double
    let firstStart: Date
    let lastEnd: Date
}

struct WorkoutDeleteResult: Equatable {
    let deletedWorkoutCount: Int
}

struct StepWriteResult: Equatable {
    let batchID: String
    let dayCount: Int
    let sampleCount: Int
    let totalSteps: Int
    let firstStart: Date
    let lastEnd: Date
}

struct StepDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct MenstrualWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let cycleCount: Int
    let firstDate: Date
    let lastDate: Date
}

struct MenstrualDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct BodyTemperatureWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let baselineDegreesCelsius: Double
    let firstDate: Date
    let lastDate: Date
}

struct BodyTemperatureDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct WeightWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
    let baselineKilograms: Double
    let firstDate: Date
    let lastDate: Date
}

struct WeightDeleteResult: Equatable {
    let deletedSampleCount: Int
}

struct WaterWriteResult: Equatable {
    let batchID: String
    let sampleCount: Int
}

struct WaterDeleteResult: Equatable {
    let deletedSampleCount: Int
}

enum HealthStoreError: LocalizedError {
    case healthDataUnavailable
    case sleepTypeUnavailable
    case hrvTypeUnavailable
    case restingHeartRateTypeUnavailable
    case bmrTypeUnavailable
    case workoutTypeUnavailable
    case stepTypeUnavailable
    case menstrualTypeUnavailable
    case bodyTemperatureTypeUnavailable
    case wristTemperatureTypeUnavailable
    case weightTypeUnavailable
    case waterTypeUnavailable
    case authorizationRequired
    case emptySleepRequest
    case emptyHRVRequest
    case emptyRestingHeartRateRequest
    case emptyBMRRequest
    case emptyWorkoutRequest
    case emptyStepRequest
    case emptyMenstrualRequest
    case emptyBodyTemperatureRequest
    case emptyWeightRequest
    case emptyWaterRequest

    var errorDescription: String? {
        switch self {
        case .healthDataUnavailable:
            return "当前环境不支持 HealthKit。请在已开启 Health 的 iPhone 真机上运行。"
        case .sleepTypeUnavailable:
            return "当前系统无法创建 sleepAnalysis 类型。"
        case .hrvTypeUnavailable:
            return "当前系统无法创建 HRV 类型。"
        case .restingHeartRateTypeUnavailable:
            return "当前系统无法创建 restingHeartRate 类型。"
        case .bmrTypeUnavailable:
            return "当前系统无法创建 basalEnergyBurned 类型。"
        case .workoutTypeUnavailable:
            return "当前系统无法创建 workout 类型。"
        case .stepTypeUnavailable:
            return "当前系统无法创建 stepCount 类型。"
        case .menstrualTypeUnavailable:
            return "当前系统无法创建 menstrualFlow 类型。"
        case .bodyTemperatureTypeUnavailable:
            return "当前系统无法创建 bodyTemperature 类型。"
        case .wristTemperatureTypeUnavailable:
            return "当前系统无法创建 appleSleepingWristTemperature 类型。"
        case .weightTypeUnavailable:
            return "当前系统无法创建 bodyMass 类型。"
        case .waterTypeUnavailable:
            return "当前系统无法创建 dietaryWater 类型。"
        case .authorizationRequired:
            return "没有拿到 Health 写入权限。"
        case .emptySleepRequest:
            return "没有可写入的 sleep data。请检查晚数和睡眠时长。"
        case .emptyHRVRequest:
            return "没有可写入的 HRV 数据。请检查天数设置。"
        case .emptyRestingHeartRateRequest:
            return "没有可写入的静息心率数据。请检查天数和静息心率设置。"
        case .emptyBMRRequest:
            return "没有可写入的 BMR 数据。请检查天数和每日千卡设置。"
        case .emptyWorkoutRequest:
            return "没有可写入的锻炼数据。请检查天数和每周次数。"
        case .emptyStepRequest:
            return "没有可写入的步数数据。请检查天数和日均步数。"
        case .emptyMenstrualRequest:
            return "没有可写入的经期数据。请检查天数、周期长度和经期长度。"
        case .emptyBodyTemperatureRequest:
            return "没有可写入的体温数据。请检查天数和体温设置。"
        case .emptyWeightRequest:
            return "没有可写入的体重数据。请检查天数和体重设置。"
        case .emptyWaterRequest:
            return "喝水记录的天数和每条水量必须大于 0。"
        }
    }
}

final class HealthKitStore: HealthDataWriting {
    private static let batchIDKey = "io.tuist.generate-sleep-data.batch-id"
    private static let sampleKindKey = "io.tuist.generate-sleep-data.sample-kind"

    private let healthStore: HKHealthStore

    init(healthStore: HKHealthStore = HKHealthStore()) {
        self.healthStore = healthStore
    }

    func authorizationStatus(for mode: HealthDataMode) -> HealthAuthorizationState {
        guard HKHealthStore.isHealthDataAvailable() else {
            return .unavailable
        }

        guard let sampleType = sampleType(for: mode) else {
            return .unavailable
        }

        // HealthKit deliberately does not disclose read authorization status.
        // Wrist temperature is also not shareable, so represent its API
        // capability instead of pretending a writable authorization exists.
        if mode == .wristTemperature {
            return .readOnly
        }

        switch healthStore.authorizationStatus(for: sampleType) {
        case .notDetermined:
            return .notDetermined
        case .sharingDenied:
            return .sharingDenied
        case .sharingAuthorized:
            return .sharingAuthorized
        @unknown default:
            return .notDetermined
        }
    }

    func requestAuthorization(for mode: HealthDataMode) async throws -> HealthAuthorizationState {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        if mode == .wristTemperature {
            let wristTemperatureType = try requireWristTemperatureType()
            try await requestAuthorization(toShare: [], read: [wristTemperatureType])
            return .readOnly
        }

        try await requestAuthorization(toShare: try shareTypes(for: mode), read: [])

        return authorizationStatus(for: mode)
    }

    func requestAuthorizationForAll() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        var writableTypes = Set<HKSampleType>()
        for mode in HealthDataMode.allCases where mode.isWritable {
            writableTypes.formUnion(try shareTypes(for: mode))
        }

        let wristTemperatureType = try requireWristTemperatureType()
        try await requestAuthorization(toShare: writableTypes, read: [wristTemperatureType])
    }

    private func requestAuthorization(
        toShare shareTypes: Set<HKSampleType>,
        read readTypes: Set<HKObjectType>
    ) async throws {

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if success {
                    continuation.resume(returning: ())
                    return
                }

                continuation.resume(throwing: HealthStoreError.authorizationRequired)
            }
        }
    }

    func writeSleepData(for request: SleepGenerationRequest) async throws -> SleepWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .sleep).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let sleepType = try requireSleepType()
        let sessions = request.makeSessions()
        guard !sessions.isEmpty else {
            throw HealthStoreError.emptySleepRequest
        }

        let batchID = UUID().uuidString
        let samples = makeSleepSamples(for: sessions, sleepType: sleepType, batchID: batchID)
        logSleepWrite(batchID: batchID, request: request, sessions: sessions, sampleCount: samples.count)
        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][Sleep] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return SleepWriteResult(
            batchID: batchID,
            sessionCount: sessions.count,
            sampleCount: samples.count
        )
    }

    func writeHRVData(for request: HRVWriteRequest) async throws -> HRVWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .hrv).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let hrvType = try requireHRVType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyHRVRequest
        }

        let batchID = UUID().uuidString
        let unit = HKUnit.secondUnit(with: .milli)
        let samples = daySamples.map { daySample in
            HKQuantitySample(
                type: hrvType,
                quantity: HKQuantity(unit: unit, doubleValue: daySample.valueMilliseconds),
                start: daySample.date,
                end: daySample.date,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "hrv",
                ]
            )
        }
        logHRVWrite(batchID: batchID, request: request, sampleCount: samples.count)

        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][HRV] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return HRVWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            baselineMilliseconds: request.valueMilliseconds,
            firstDate: firstSample.date,
            lastDate: lastSample.date
        )
    }

    func writeRestingHeartRateData(for request: RestingHeartRateGenerationRequest) async throws -> RestingHeartRateWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .restingHeartRate).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let restingHeartRateType = try requireRestingHeartRateType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyRestingHeartRateRequest
        }

        let batchID = UUID().uuidString
        let unit = HKUnit.count().unitDivided(by: .minute())
        let samples = daySamples.map { daySample in
            HKQuantitySample(
                type: restingHeartRateType,
                quantity: HKQuantity(unit: unit, doubleValue: daySample.beatsPerMinute),
                start: daySample.date,
                end: daySample.date,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "restingHeartRate",
                ]
            )
        }
        logRestingHeartRateWrite(batchID: batchID, request: request, sampleCount: samples.count)

        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][RestingHeartRate] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return RestingHeartRateWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            baselineBeatsPerMinute: request.averageBeatsPerMinute,
            firstDate: firstSample.date,
            lastDate: lastSample.date
        )
    }

    func writeBMRData(for request: BMRGenerationRequest) async throws -> BMRWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .bmr).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let bmrType = try requireBMRType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyBMRRequest
        }

        let batchID = UUID().uuidString
        let samples = daySamples.map { daySample in
            HKQuantitySample(
                type: bmrType,
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: daySample.kilocalories),
                start: daySample.interval.start,
                end: daySample.interval.end,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "basalEnergyBurned",
                ]
            )
        }
        logBMRWrite(batchID: batchID, request: request, sampleCount: samples.count)

        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][BMR] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return BMRWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            baselineKilocaloriesPerDay: request.averageKilocaloriesPerDay,
            totalKilocalories: daySamples.reduce(0) { $0 + $1.kilocalories },
            firstDate: firstSample.interval.start,
            lastDate: lastSample.interval.start
        )
    }

    func writeWorkoutData(for request: WorkoutGenerationRequest) async throws -> WorkoutWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .workout).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let sessions = request.makeSessions()
        guard let firstSession = sessions.first, let lastSession = sessions.last else {
            throw HealthStoreError.emptyWorkoutRequest
        }

        let batchID = UUID().uuidString
        logWorkoutWrite(batchID: batchID, request: request, sessions: sessions)

        for (index, session) in sessions.enumerated() {
            try await saveWorkout(session: session, batchID: batchID, index: index)
        }

        print("[HealthWrite][Workout] save succeeded. batchID=\(batchID) workoutCount=\(sessions.count)")

        return WorkoutWriteResult(
            batchID: batchID,
            workoutCount: sessions.count,
            totalKilocalories: sessions.reduce(0) { $0 + $1.kilocalories },
            firstStart: firstSession.start,
            lastEnd: lastSession.end
        )
    }

    func writeStepData(for request: StepGenerationRequest) async throws -> StepWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .steps).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let stepType = try requireStepType()
        let sessions = request.makeSessions()
        guard let firstSession = sessions.first, let lastSession = sessions.last,
              let firstStart = firstSession.samples.first?.interval.start,
              let lastEnd = lastSession.samples.last?.interval.end else {
            throw HealthStoreError.emptyStepRequest
        }

        let batchID = UUID().uuidString
        let samples = makeStepSamples(for: sessions, stepType: stepType, batchID: batchID)
        logStepWrite(batchID: batchID, request: request, sessions: sessions, sampleCount: samples.count)

        // Chunk the save so a full year (~5000 samples) stays within a sane batch size.
        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][Steps] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return StepWriteResult(
            batchID: batchID,
            dayCount: sessions.count,
            sampleCount: samples.count,
            totalSteps: sessions.reduce(0) { $0 + $1.totalSteps },
            firstStart: firstStart,
            lastEnd: lastEnd
        )
    }

    func writeMenstrualData(for request: MenstrualGenerationRequest) async throws -> MenstrualWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .menstrual).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let menstrualType = try requireMenstrualType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyMenstrualRequest
        }

        let batchID = UUID().uuidString
        let samples = makeMenstrualSamples(for: daySamples, menstrualType: menstrualType, batchID: batchID)
        let cycleCount = daySamples.filter(\.isCycleStart).count
        logMenstrualWrite(batchID: batchID, request: request, sampleCount: samples.count, cycleCount: cycleCount)

        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][Menstrual] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return MenstrualWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            cycleCount: cycleCount,
            firstDate: firstSample.date,
            lastDate: lastSample.date
        )
    }

    func writeBodyTemperatureData(
        for request: BodyTemperatureGenerationRequest
    ) async throws -> BodyTemperatureWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .bodyTemperature).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let temperatureType = try requireBodyTemperatureType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyBodyTemperatureRequest
        }

        let batchID = UUID().uuidString
        let samples = daySamples.map { daySample in
            HKQuantitySample(
                type: temperatureType,
                quantity: HKQuantity(unit: .degreeCelsius(), doubleValue: daySample.degreesCelsius),
                start: daySample.date,
                end: daySample.date,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    HKMetadataKeyBodyTemperatureSensorLocation: HKBodyTemperatureSensorLocation.body.rawValue,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "bodyTemperature",
                ]
            )
        }

        logBodyTemperatureWrite(batchID: batchID, request: request, sampleCount: samples.count)
        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][BodyTemperature] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return BodyTemperatureWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            baselineDegreesCelsius: request.baselineDegreesCelsius,
            firstDate: firstSample.date,
            lastDate: lastSample.date
        )
    }

    func writeWeightData(for request: WeightGenerationRequest) async throws -> WeightWriteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .weight).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let weightType = try requireWeightType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyWeightRequest
        }

        let batchID = UUID().uuidString
        let samples = daySamples.map { daySample in
            HKQuantitySample(
                type: weightType,
                quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: daySample.kilograms),
                start: daySample.date,
                end: daySample.date,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "bodyMass",
                ]
            )
        }

        logWeightWrite(batchID: batchID, request: request, sampleCount: samples.count)
        for chunk in stride(from: 0, to: samples.count, by: 1000) {
            let upperBound = min(chunk + 1000, samples.count)
            try await save(Array(samples[chunk..<upperBound]))
        }
        print("[HealthWrite][Weight] save succeeded. batchID=\(batchID) sampleCount=\(samples.count)")

        return WeightWriteResult(
            batchID: batchID,
            sampleCount: samples.count,
            baselineKilograms: request.baselineKilograms,
            firstDate: firstSample.date,
            lastDate: lastSample.date
        )
    }

    func writeWaterData(for request: WaterGenerationRequest) async throws -> WaterWriteResult {
        let waterType = try authorizedWaterType()
        let waterSamples = request.makeSamples()
        guard !waterSamples.isEmpty else {
            throw HealthStoreError.emptyWaterRequest
        }

        let batchID = UUID().uuidString
        let milliliter = HKUnit.literUnit(with: .milli)
        let samples = waterSamples.map { sample in
            HKQuantitySample(
                type: waterType,
                quantity: HKQuantity(unit: milliliter, doubleValue: Double(sample.milliliters)),
                start: sample.date,
                end: sample.date,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "dietaryWater",
                ]
            )
        }

        print("[HealthWrite][Water] preparing save. batchID=\(batchID) sampleCount=\(samples.count) millilitersPerSample=\(request.milliliters)")
        try await save(samples)
        print("[HealthWrite][Water] save succeeded. batchID=\(batchID)")

        return WaterWriteResult(batchID: batchID, sampleCount: samples.count)
    }

    func deleteGeneratedSleepData(for request: SleepGenerationRequest) async throws -> SleepDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .sleep).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let sleepType = try requireSleepType()
        let sessions = request.makeSessions()
        guard let firstSession = sessions.first, let lastSession = sessions.last else {
            throw HealthStoreError.emptySleepRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSession.bedtime,
            end: lastSession.wakeTime,
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: sleepType, predicate: predicate)

        return SleepDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedHRVData(for request: HRVWriteRequest) async throws -> HRVDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .hrv).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let hrvType = try requireHRVType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyHRVRequest
        }

        // HRV samples are instantaneous, so nudge the end out by a minute to make
        // sure the final day's reading is inside the range.
        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.date,
            end: lastSample.date.addingTimeInterval(60),
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: hrvType, predicate: predicate)

        return HRVDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedRestingHeartRateData(for request: RestingHeartRateGenerationRequest) async throws -> RestingHeartRateDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .restingHeartRate).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let restingHeartRateType = try requireRestingHeartRateType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyRestingHeartRateRequest
        }

        // Resting heart rate samples are instantaneous, so nudge the end out by a
        // minute to make sure the final day's reading is inside the range.
        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.date,
            end: lastSample.date.addingTimeInterval(60),
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: restingHeartRateType, predicate: predicate)

        return RestingHeartRateDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedBMRData(for request: BMRGenerationRequest) async throws -> BMRDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .bmr).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let bmrType = try requireBMRType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyBMRRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.interval.start,
            end: lastSample.interval.end,
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: bmrType, predicate: predicate)

        return BMRDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedWorkoutData(for request: WorkoutGenerationRequest) async throws -> WorkoutDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .workout).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let sessions = request.makeSessions()
        guard let firstSession = sessions.first, let lastSession = sessions.last else {
            throw HealthStoreError.emptyWorkoutRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSession.start,
            end: lastSession.end,
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedWorkoutCount = try await deleteObjects(of: HKObjectType.workoutType(), predicate: predicate)

        return WorkoutDeleteResult(deletedWorkoutCount: deletedWorkoutCount)
    }

    func deleteGeneratedStepData(for request: StepGenerationRequest) async throws -> StepDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .steps).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let stepType = try requireStepType()
        let sessions = request.makeSessions()
        guard let firstStart = sessions.first?.samples.first?.interval.start,
              let lastEnd = sessions.last?.samples.last?.interval.end else {
            throw HealthStoreError.emptyStepRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstStart,
            end: lastEnd,
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: stepType, predicate: predicate)

        return StepDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedMenstrualData(for request: MenstrualGenerationRequest) async throws -> MenstrualDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .menstrual).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let menstrualType = try requireMenstrualType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyMenstrualRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.date,
            end: lastSample.date.addingTimeInterval(24 * 60 * 60),
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: menstrualType, predicate: predicate)

        return MenstrualDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedBodyTemperatureData(
        for request: BodyTemperatureGenerationRequest
    ) async throws -> BodyTemperatureDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .bodyTemperature).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let temperatureType = try requireBodyTemperatureType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyBodyTemperatureRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.date,
            end: lastSample.date.addingTimeInterval(60),
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: temperatureType, predicate: predicate)

        return BodyTemperatureDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedWeightData(
        for request: WeightGenerationRequest
    ) async throws -> WeightDeleteResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }

        guard authorizationStatus(for: .weight).isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }

        let weightType = try requireWeightType()
        let daySamples = request.makeSamples()
        guard let firstSample = daySamples.first, let lastSample = daySamples.last else {
            throw HealthStoreError.emptyWeightRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: firstSample.date,
            end: lastSample.date.addingTimeInterval(60),
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: weightType, predicate: predicate)

        return WeightDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    func deleteGeneratedWaterData(for request: WaterGenerationRequest) async throws -> WaterDeleteResult {
        let waterType = try authorizedWaterType()
        guard let range = request.dateRange() else {
            throw HealthStoreError.emptyWaterRequest
        }

        let datePredicate = HKQuery.predicateForSamples(
            withStart: range.start,
            end: range.end,
            options: .strictStartDate
        )
        let metadataPredicate = HKQuery.predicateForObjects(withMetadataKey: Self.batchIDKey)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, metadataPredicate])
        let deletedSampleCount = try await deleteObjects(of: waterType, predicate: predicate)

        return WaterDeleteResult(deletedSampleCount: deletedSampleCount)
    }

    private func saveWorkout(session: WorkoutSession, batchID: String, index: Int) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType(for: session.kind)

        let builder = HKWorkoutBuilder(
            healthStore: healthStore,
            configuration: configuration,
            device: nil
        )

        try await builder.beginCollection(at: session.start)

        try await builder.addMetadata([
            HKMetadataKeyWasUserEntered: true,
            Self.batchIDKey: batchID,
            Self.sampleKindKey: "workout",
            "io.tuist.generate-sleep-data.session-index": index,
            "io.tuist.generate-sleep-data.workout-kind": session.kind.rawValue,
        ])

        var samples: [HKSample] = []

        if session.kilocalories > 0,
           let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
            let energy = HKQuantity(unit: .kilocalorie(), doubleValue: session.kilocalories)
            samples.append(
                HKQuantitySample(
                    type: energyType,
                    quantity: energy,
                    start: session.start,
                    end: session.end
                )
            )
        }

        if let distanceMeters = session.distanceMeters,
           distanceMeters > 0,
           let distanceType = distanceQuantityType(for: session.kind) {
            let distance = HKQuantity(unit: .meter(), doubleValue: distanceMeters)
            samples.append(
                HKQuantitySample(
                    type: distanceType,
                    quantity: distance,
                    start: session.start,
                    end: session.end
                )
            )
        }

        if !samples.isEmpty {
            try await builder.addSamples(samples)
        }

        try await builder.endCollection(at: session.end)
        _ = try await builder.finishWorkout()
    }

    private func activityType(for kind: WorkoutKind) -> HKWorkoutActivityType {
        switch kind {
        case .running:
            return .running
        case .walking:
            return .walking
        case .cycling:
            return .cycling
        case .strength:
            return .functionalStrengthTraining
        case .hiking:
            return .hiking
        case .yoga:
            return .yoga
        case .swimming:
            return .swimming
        }
    }

    private func distanceQuantityType(for kind: WorkoutKind) -> HKQuantityType? {
        guard let distanceKind = kind.distanceKind else {
            return nil
        }

        let identifier: HKQuantityTypeIdentifier
        switch distanceKind {
        case .walkingRunning:
            identifier = .distanceWalkingRunning
        case .cycling:
            identifier = .distanceCycling
        case .swimming:
            identifier = .distanceSwimming
        }

        return HKObjectType.quantityType(forIdentifier: identifier)
    }

    private func sampleType(for mode: HealthDataMode) -> HKSampleType? {
        switch mode {
        case .sleep:
            return HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        case .hrv:
            return HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)
        case .restingHeartRate:
            return HKObjectType.quantityType(forIdentifier: .restingHeartRate)
        case .bmr:
            return HKObjectType.quantityType(forIdentifier: .basalEnergyBurned)
        case .workout:
            return HKObjectType.workoutType()
        case .steps:
            return HKObjectType.quantityType(forIdentifier: .stepCount)
        case .menstrual:
            return HKObjectType.categoryType(forIdentifier: .menstrualFlow)
        case .bodyTemperature:
            return HKObjectType.quantityType(forIdentifier: .bodyTemperature)
        case .wristTemperature:
            return HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature)
        case .weight:
            return HKObjectType.quantityType(forIdentifier: .bodyMass)
        case .water:
            return HKObjectType.quantityType(forIdentifier: .dietaryWater)
        }
    }

    private func requireSampleType(for mode: HealthDataMode) throws -> HKSampleType {
        guard let sampleType = sampleType(for: mode) else {
            switch mode {
            case .sleep:
                throw HealthStoreError.sleepTypeUnavailable
            case .hrv:
                throw HealthStoreError.hrvTypeUnavailable
            case .restingHeartRate:
                throw HealthStoreError.restingHeartRateTypeUnavailable
            case .bmr:
                throw HealthStoreError.bmrTypeUnavailable
            case .workout:
                throw HealthStoreError.workoutTypeUnavailable
            case .steps:
                throw HealthStoreError.stepTypeUnavailable
            case .menstrual:
                throw HealthStoreError.menstrualTypeUnavailable
            case .bodyTemperature:
                throw HealthStoreError.bodyTemperatureTypeUnavailable
            case .wristTemperature:
                throw HealthStoreError.wristTemperatureTypeUnavailable
            case .weight:
                throw HealthStoreError.weightTypeUnavailable
            case .water:
                throw HealthStoreError.waterTypeUnavailable
            }
        }

        return sampleType
    }

    private func shareTypes(for mode: HealthDataMode) throws -> Set<HKSampleType> {
        switch mode {
        case .sleep, .hrv, .restingHeartRate, .bmr, .steps, .menstrual, .bodyTemperature, .weight, .water:
            return [try requireSampleType(for: mode)]
        case .workout:
            var types: Set<HKSampleType> = [HKObjectType.workoutType()]
            let quantityIdentifiers: [HKQuantityTypeIdentifier] = [
                .activeEnergyBurned,
                .distanceWalkingRunning,
                .distanceCycling,
                .distanceSwimming,
            ]
            for identifier in quantityIdentifiers {
                if let type = HKObjectType.quantityType(forIdentifier: identifier) {
                    types.insert(type)
                }
            }
            return types
        case .wristTemperature:
            return []
        }
    }

    private func requireSleepType() throws -> HKCategoryType {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw HealthStoreError.sleepTypeUnavailable
        }

        return sleepType
    }

    private func requireHRVType() throws -> HKQuantityType {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else {
            throw HealthStoreError.hrvTypeUnavailable
        }

        return hrvType
    }

    private func requireRestingHeartRateType() throws -> HKQuantityType {
        guard let restingHeartRateType = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else {
            throw HealthStoreError.restingHeartRateTypeUnavailable
        }

        return restingHeartRateType
    }

    private func requireBMRType() throws -> HKQuantityType {
        guard let bmrType = HKObjectType.quantityType(forIdentifier: .basalEnergyBurned) else {
            throw HealthStoreError.bmrTypeUnavailable
        }

        return bmrType
    }

    private func requireStepType() throws -> HKQuantityType {
        guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            throw HealthStoreError.stepTypeUnavailable
        }

        return stepType
    }

    private func requireMenstrualType() throws -> HKCategoryType {
        guard let menstrualType = HKObjectType.categoryType(forIdentifier: .menstrualFlow) else {
            throw HealthStoreError.menstrualTypeUnavailable
        }

        return menstrualType
    }

    private func requireBodyTemperatureType() throws -> HKQuantityType {
        guard let temperatureType = HKObjectType.quantityType(forIdentifier: .bodyTemperature) else {
            throw HealthStoreError.bodyTemperatureTypeUnavailable
        }

        return temperatureType
    }

    private func requireWristTemperatureType() throws -> HKQuantityType {
        guard let temperatureType = HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature) else {
            throw HealthStoreError.wristTemperatureTypeUnavailable
        }

        return temperatureType
    }

    private func requireWeightType() throws -> HKQuantityType {
        guard let weightType = HKObjectType.quantityType(forIdentifier: .bodyMass) else {
            throw HealthStoreError.weightTypeUnavailable
        }

        return weightType
    }

    private func authorizedWaterType() throws -> HKQuantityType {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthStoreError.healthDataUnavailable
        }
        guard let waterType = try requireSampleType(for: .water) as? HKQuantityType else {
            throw HealthStoreError.waterTypeUnavailable
        }
        guard healthStore.authorizationStatus(for: waterType) == .sharingAuthorized else {
            throw HealthStoreError.authorizationRequired
        }
        return waterType
    }

    private func makeMenstrualSamples(
        for daySamples: [MenstrualDaySample],
        menstrualType: HKCategoryType,
        batchID: String
    ) -> [HKCategorySample] {
        let calendar = Calendar.current
        return daySamples.enumerated().map { index, daySample in
            let start = calendar.startOfDay(for: daySample.date)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(24 * 60 * 60)
            return HKCategorySample(
                type: menstrualType,
                value: menstrualFlowValue(for: daySample.flow).rawValue,
                start: start,
                end: end,
                metadata: [
                    HKMetadataKeyWasUserEntered: true,
                    // Required for menstrualFlow samples; marks the first day of a cycle.
                    HKMetadataKeyMenstrualCycleStart: daySample.isCycleStart,
                    Self.batchIDKey: batchID,
                    Self.sampleKindKey: "menstrualFlow",
                    "io.tuist.generate-sleep-data.day-index": index,
                ]
            )
        }
    }

    private func menstrualFlowValue(for flow: MenstrualFlowLevel) -> HKCategoryValueMenstrualFlow {
        switch flow {
        case .light:
            return .light
        case .medium:
            return .medium
        case .heavy:
            return .heavy
        }
    }

    private func makeStepSamples(
        for sessions: [StepDaySession],
        stepType: HKQuantityType,
        batchID: String
    ) -> [HKQuantitySample] {
        sessions.enumerated().flatMap { dayIndex, session in
            session.samples.enumerated().map { hourIndex, sample in
                HKQuantitySample(
                    type: stepType,
                    quantity: HKQuantity(unit: .count(), doubleValue: Double(sample.steps)),
                    start: sample.interval.start,
                    end: sample.interval.end,
                    metadata: [
                        HKMetadataKeyWasUserEntered: true,
                        Self.batchIDKey: batchID,
                        Self.sampleKindKey: "stepCount",
                        "io.tuist.generate-sleep-data.day-index": dayIndex,
                        "io.tuist.generate-sleep-data.hour-index": hourIndex,
                    ]
                )
            }
        }
    }

    private func makeSleepSamples(
        for sessions: [SleepSession],
        sleepType: HKCategoryType,
        batchID: String
    ) -> [HKCategorySample] {
        sessions.enumerated().flatMap { index, session in
            let baseMetadata: [String: Any] = [
                HKMetadataKeyWasUserEntered: true,
                Self.batchIDKey: batchID,
                "io.tuist.generate-sleep-data.session-index": index,
            ]

            let inBed = HKCategorySample(
                type: sleepType,
                value: HKCategoryValueSleepAnalysis.inBed.rawValue,
                start: session.inBedInterval.start,
                end: session.inBedInterval.end,
                metadata: baseMetadata.merging([Self.sampleKindKey: "inBed"]) { _, new in new }
            )

            let stageSamples = session.stageSegments.enumerated().map { stageIndex, segment in
                HKCategorySample(
                    type: sleepType,
                    value: healthKitValue(for: segment.stage).rawValue,
                    start: segment.interval.start,
                    end: segment.interval.end,
                    metadata: baseMetadata.merging(
                        [
                            Self.sampleKindKey: segment.stage.rawValue,
                            "io.tuist.generate-sleep-data.stage-index": stageIndex,
                        ]
                    ) { _, new in new }
                )
            }

            return [inBed] + stageSamples
        }
    }

    private func healthKitValue(for stage: SleepStage) -> HKCategoryValueSleepAnalysis {
        switch stage {
        case .awake:
            return .awake
        case .core:
            return .asleepCore
        case .deep:
            return .asleepDeep
        case .rem:
            return .asleepREM
        }
    }

    private func save(_ samples: [HKSample]) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.save(samples) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if success {
                    continuation.resume(returning: ())
                    return
                }

                continuation.resume(throwing: HealthStoreError.authorizationRequired)
            }
        }
    }

    private func logSleepWrite(
        batchID: String,
        request: SleepGenerationRequest,
        sessions: [SleepSession],
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][Sleep] preparing save.
            batchID=\(batchID)
            sleepDate=\(Self.consoleDateFormatter.string(from: request.sleepDate))
            bedtimeTime=\(Self.consoleTimeFormatter.string(from: request.bedtimeTime))
            nights=\(request.nights)
            sleepDurationMinutes=\(request.sleepDurationMinutes)
            sleepLatencyMinutes=\(request.sleepLatencyMinutes)
            overnightAwakeMinutes=\(request.overnightAwakeMinutes)
            sessionCount=\(sessions.count)
            sampleCount=\(sampleCount)
            """
        )

        for (sessionIndex, session) in sessions.enumerated() {
            print(
                """
                [HealthWrite][Sleep][Session \(sessionIndex + 1)]
                inBedStart=\(Self.consoleDateTimeFormatter.string(from: session.inBedInterval.start))
                inBedEnd=\(Self.consoleDateTimeFormatter.string(from: session.inBedInterval.end))
                totalMinutes=\(Int(session.inBedInterval.duration / 60))
                """
            )

            for (stageIndex, segment) in session.stageSegments.enumerated() {
                print(
                    """
                    [HealthWrite][Sleep][Session \(sessionIndex + 1)][Stage \(stageIndex + 1)]
                    stage=\(segment.stage.rawValue)
                    start=\(Self.consoleDateTimeFormatter.string(from: segment.interval.start))
                    end=\(Self.consoleDateTimeFormatter.string(from: segment.interval.end))
                    minutes=\(segment.minutes)
                    """
                )
            }
        }
    }

    private func logHRVWrite(batchID: String, request: HRVWriteRequest, sampleCount: Int) {
        print(
            """
            [HealthWrite][HRV] preparing save.
            batchID=\(batchID)
            preset=\(request.preset.rawValue)
            state=\(request.preset.title)
            recordDate=\(Self.consoleDateFormatter.string(from: request.recordDate))
            sampleTime=\(Self.consoleTimeFormatter.string(from: request.sampleTime))
            days=\(request.days)
            baselineMilliseconds=\(request.valueMilliseconds)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logRestingHeartRateWrite(
        batchID: String,
        request: RestingHeartRateGenerationRequest,
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][RestingHeartRate] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            sampleTime=\(Self.consoleTimeFormatter.string(from: request.sampleTime))
            days=\(request.days)
            averageBeatsPerMinute=\(request.averageBeatsPerMinute)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logBMRWrite(
        batchID: String,
        request: BMRGenerationRequest,
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][BMR] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            days=\(request.days)
            averageKilocaloriesPerDay=\(request.averageKilocaloriesPerDay)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logWorkoutWrite(
        batchID: String,
        request: WorkoutGenerationRequest,
        sessions: [WorkoutSession]
    ) {
        print(
            """
            [HealthWrite][Workout] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            days=\(request.days)
            workoutsPerWeek=\(request.workoutsPerWeek)
            workoutsPerDay=\(request.workoutsPerDay)
            workoutCount=\(sessions.count)
            """
        )
    }

    private func logStepWrite(
        batchID: String,
        request: StepGenerationRequest,
        sessions: [StepDaySession],
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][Steps] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            days=\(request.days)
            averageStepsPerDay=\(request.averageStepsPerDay)
            dayCount=\(sessions.count)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logMenstrualWrite(
        batchID: String,
        request: MenstrualGenerationRequest,
        sampleCount: Int,
        cycleCount: Int
    ) {
        print(
            """
            [HealthWrite][Menstrual] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            days=\(request.days)
            cycleLength=\(request.cycleLength)
            periodLength=\(request.periodLength)
            cycleCount=\(cycleCount)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logBodyTemperatureWrite(
        batchID: String,
        request: BodyTemperatureGenerationRequest,
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][BodyTemperature] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            sampleTime=\(Self.consoleTimeFormatter.string(from: request.sampleTime))
            days=\(request.days)
            baselineDegreesCelsius=\(request.baselineDegreesCelsius)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func logWeightWrite(
        batchID: String,
        request: WeightGenerationRequest,
        sampleCount: Int
    ) {
        print(
            """
            [HealthWrite][Weight] preparing save.
            batchID=\(batchID)
            endDate=\(Self.consoleDateFormatter.string(from: request.endDate))
            sampleTime=\(Self.consoleTimeFormatter.string(from: request.sampleTime))
            days=\(request.days)
            baselineKilograms=\(request.baselineKilograms)
            sampleCount=\(sampleCount)
            """
        )
    }

    private func deleteObjects(of type: HKObjectType, predicate: NSPredicate) async throws -> Int {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            healthStore.deleteObjects(of: type, predicate: predicate) { success, deletedObjectCount, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard success else {
                    continuation.resume(throwing: HealthStoreError.authorizationRequired)
                    return
                }

                continuation.resume(returning: deletedObjectCount)
            }
        }
    }

    private static let consoleDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let consoleTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private static let consoleDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()
}
