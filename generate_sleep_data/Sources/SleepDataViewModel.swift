/// Purpose:
/// UI-facing state and actions for the one-screen Health data generator.
///
/// Responsibilities:
/// Hold editable parameters for each supported Health data mode, coordinate
/// per-module and batch authorization/generation actions, translate write/delete
/// results into user-facing text, and keep SwiftUI free from HealthKit calls.
///
/// Inputs and Outputs:
/// Inputs are form edits and async responses from `HealthDataWriting`. Outputs
/// are published view state, status messages, and human-readable summaries.
///
/// Non-Goals:
/// This file does not define layout or perform the actual HealthKit persistence.
import SwiftUI

@MainActor
final class SleepDataViewModel: ObservableObject {
    @Published var selectedMode: HealthDataMode
    @Published var request: SleepGenerationRequest
    @Published var hrvRequest: HRVWriteRequest
    @Published var restingHeartRateRequest: RestingHeartRateGenerationRequest
    @Published var bmrRequest: BMRGenerationRequest
    @Published var workoutRequest: WorkoutGenerationRequest
    @Published var stepRequest: StepGenerationRequest
    @Published var menstrualRequest: MenstrualGenerationRequest
    @Published var bodyTemperatureRequest: BodyTemperatureGenerationRequest
    @Published var weightRequest: WeightGenerationRequest
    @Published var waterRequest: WaterGenerationRequest
    @Published private(set) var authorizationState: HealthAuthorizationState
    @Published private(set) var isWorking = false
    @Published private(set) var statusMessage: String?

    private let healthStore: HealthDataWriting
    private let calendar: Calendar
    private let now: () -> Date

    init(
        healthStore: HealthDataWriting = HealthKitStore(),
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.healthStore = healthStore
        self.calendar = calendar
        self.now = now
        self.selectedMode = .sleep
        self.request = SleepGenerationRequest.default(calendar: calendar, now: now())
        self.hrvRequest = HRVWriteRequest.default(calendar: calendar, now: now())
        self.restingHeartRateRequest = RestingHeartRateGenerationRequest.default(calendar: calendar, now: now())
        self.bmrRequest = BMRGenerationRequest.default(calendar: calendar, now: now())
        self.workoutRequest = WorkoutGenerationRequest.default(calendar: calendar, now: now())
        self.stepRequest = StepGenerationRequest.default(calendar: calendar, now: now())
        self.menstrualRequest = MenstrualGenerationRequest.default(calendar: calendar, now: now())
        self.bodyTemperatureRequest = BodyTemperatureGenerationRequest.default(calendar: calendar, now: now())
        self.weightRequest = WeightGenerationRequest.default(calendar: calendar, now: now())
        self.waterRequest = WaterGenerationRequest.default(calendar: calendar, now: now())
        self.authorizationState = healthStore.authorizationStatus(for: .sleep)
    }

    var navigationTitle: String {
        selectedMode.navigationTitle
    }

    var authorizationIconName: String {
        switch authorizationState {
        case .sharingAuthorized:
            return "checkmark.shield.fill"
        case .sharingDenied:
            return "exclamationmark.shield.fill"
        case .notDetermined:
            return "heart.text.square.fill"
        case .unavailable:
            return "iphone.slash"
        case .readOnly:
            return "eye.fill"
        }
    }

    var authorizationTint: Color {
        switch authorizationState {
        case .sharingAuthorized:
            return .green
        case .sharingDenied:
            return .orange
        case .notDetermined:
            return .blue
        case .unavailable:
            return .secondary
        case .readOnly:
            return .blue
        }
    }

    var authorizationTitle: String {
        switch authorizationState {
        case .sharingAuthorized:
            return "已获得 Health 写入权限"
        case .sharingDenied:
            return "Health 写入权限被拒绝"
        case .notDetermined:
            return "尚未请求 Health 权限"
        case .unavailable:
            return "当前环境无法使用 HealthKit"
        case .readOnly:
            return "HealthKit 只允许读取"
        }
    }

    var authorizationDescription: String {
        switch authorizationState {
        case .sharingAuthorized:
            switch selectedMode {
            case .sleep:
                return "现在可以把生成的 sleep data 直接写入到 Apple Health。"
            case .hrv:
                return "现在可以把今天的 HRV 直接写入到 Apple Health。"
            case .restingHeartRate:
                return "现在可以把生成的静息心率记录直接写入到 Apple Health。"
            case .bmr:
                return "现在可以把生成的 BMR 记录直接写入到 Apple Health。"
            case .workout:
                return "现在可以把生成的锻炼记录直接写入到 Apple Health。"
            case .steps:
                return "现在可以把生成的步数记录直接写入到 Apple Health。"
            case .menstrual:
                return "现在可以把生成的经期记录直接写入到 Apple Health。"
            case .bodyTemperature:
                return "现在可以把生成的体温记录直接写入到 Apple Health。"
            case .wristTemperature:
                return "Apple 不允许第三方 app 写入手腕温度。"
            case .weight:
                return "现在可以把生成的体重记录直接写入到 Apple Health。"
            case .water:
                return "现在可以把生成的喝水记录写入到 Apple 健康。"
            }
        case .sharingDenied:
            return "请到系统设置里的 Health 权限页重新打开写入权限。"
        case .notDetermined:
            switch selectedMode {
            case .sleep:
                return "首次写入前会弹出系统授权框，只申请 sleepAnalysis 写入权限。"
            case .hrv:
                return "首次写入前会弹出系统授权框，只申请 heartRateVariabilitySDNN 写入权限。"
            case .restingHeartRate:
                return "首次写入前会弹出系统授权框，只申请 restingHeartRate 写入权限。"
            case .bmr:
                return "首次写入前会弹出系统授权框，只申请 basalEnergyBurned 写入权限。"
            case .workout:
                return "首次写入前会弹出系统授权框，申请 workout、活动能量与距离的写入权限。"
            case .steps:
                return "首次写入前会弹出系统授权框，只申请 stepCount 写入权限。"
            case .menstrual:
                return "首次写入前会弹出系统授权框，只申请 menstrualFlow 写入权限。"
            case .bodyTemperature:
                return "首次写入前会弹出系统授权框，只申请 bodyTemperature 写入权限。"
            case .wristTemperature:
                return "手腕温度只支持读取授权，不能生成或写入。"
            case .weight:
                return "首次写入前会弹出系统授权框，只申请 bodyMass 写入权限。"
            case .water:
                return "首次写入前会弹出系统授权框，只申请喝水记录的写入权限。"
            }
        case .unavailable:
            return "HealthKit 不支持当前运行环境。请在已开启 Health 的 iPhone 真机上运行。"
        case .readOnly:
            return "Apple sleeping wrist temperature 是只读类型：可以请求读取权限，但第三方 app 不能写入、生成或删除此类样本。"
        }
    }

    var primaryButtonTitle: String {
        switch selectedMode {
        case .sleep:
            return authorizationState.isAuthorized ? "写入到 Health" : "授权并写入到 Health"
        case .hrv:
            return authorizationState.isAuthorized ? "写入今天的 HRV" : "授权并写入今天的 HRV"
        case .restingHeartRate:
            return authorizationState.isAuthorized ? "写入静息心率到 Health" : "授权并写入静息心率到 Health"
        case .bmr:
            return authorizationState.isAuthorized ? "写入 BMR 到 Health" : "授权并写入 BMR 到 Health"
        case .workout:
            return authorizationState.isAuthorized ? "写入锻炼记录到 Health" : "授权并写入锻炼记录到 Health"
        case .steps:
            return authorizationState.isAuthorized ? "写入步数记录到 Health" : "授权并写入步数记录到 Health"
        case .menstrual:
            return authorizationState.isAuthorized ? "写入经期记录到 Health" : "授权并写入经期记录到 Health"
        case .bodyTemperature:
            return authorizationState.isAuthorized ? "写入体温到 Health" : "授权并写入体温到 Health"
        case .wristTemperature:
            return "申请读取手腕温度权限"
        case .weight:
            return authorizationState.isAuthorized ? "写入体重到 Health" : "授权并写入体重到 Health"
        case .water:
            return authorizationState.isAuthorized ? "写入喝水记录到 Health" : "授权并写入喝水记录到 Health"
        }
    }

    var clearButtonTitle: String {
        "删除本模块当前范围数据"
    }

    var showsSleepControls: Bool {
        selectedMode == .sleep
    }

    var showsHRVControls: Bool {
        selectedMode == .hrv
    }

    var showsRestingHeartRateControls: Bool {
        selectedMode == .restingHeartRate
    }

    var showsBMRControls: Bool {
        selectedMode == .bmr
    }

    var showsWorkoutControls: Bool {
        selectedMode == .workout
    }

    var showsStepControls: Bool {
        selectedMode == .steps
    }

    var showsMenstrualControls: Bool {
        selectedMode == .menstrual
    }

    var showsBodyTemperatureControls: Bool {
        selectedMode == .bodyTemperature
    }

    var showsWristTemperatureControls: Bool {
        selectedMode == .wristTemperature
    }

    var showsWeightControls: Bool {
        selectedMode == .weight
    }

    var showsClearButton: Bool {
        selectedMode.isWritable
    }

    var sleepDateTitle: String {
        request.nights > 1 ? "最后一晚睡眠日期" : "睡眠日期"
    }

    var sleepDurationText: String {
        Self.durationText(minutes: request.sleepDurationMinutes)
    }

    var sleepLatencyText: String {
        request.sleepLatencyMinutes == 0 ? "立即入睡" : "\(request.sleepLatencyMinutes) 分钟"
    }

    var overnightAwakeText: String {
        request.overnightAwakeMinutes == 0 ? "无夜间清醒" : "\(request.overnightAwakeMinutes) 分钟"
    }

    var scheduleSummary: String {
        let sessions = request.makeSessions(calendar: calendar)
        guard let first = sessions.first, let last = sessions.last else {
            return "请至少生成 1 晚，且睡眠时长大于 0 分钟。"
        }

        let rangeText = "\(Self.dateTimeFormatter.string(from: first.bedtime)) 到 \(Self.dateTimeFormatter.string(from: last.wakeTime))"
        let sampleCount = sessions.reduce(0) { $0 + $1.sampleCount }
        return "将写入 \(sessions.count) 晚，共 \(sampleCount) 条 sample。时间范围：\(rangeText)。"
    }

    var stageSummary: String {
        let sessions = request.makeSessions(calendar: calendar)
        guard !sessions.isEmpty else {
            return "Awake 0 分钟 · Core 0 分钟 · Deep 0 分钟 · REM 0 分钟"
        }

        let totals = sessions.reduce(into: [SleepStage: Int]()) { partialResult, session in
            for stage in SleepStage.allCases {
                partialResult[stage, default: 0] += session.totalMinutes(for: stage)
            }
        }

        return SleepStage.allCases
            .map { "\($0.title) \(Self.durationText(minutes: totals[$0, default: 0]))" }
            .joined(separator: " · ")
    }

    var hrvValueText: String {
        "\(Int(hrvRequest.valueMilliseconds)) ms"
    }

    var hrvSummary: String {
        let request = currentHRVRequest
        let samples = request.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请至少生成 1 天的 HRV。"
        }

        if samples.count == 1 {
            return "今天将写入 1 条 HRV sample。记录时间：\(Self.dateTimeFormatter.string(from: last.date))。档位：\(hrvRequest.preset.title)（基准 \(hrvValueText)）。"
        }

        let rangeText = "\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
        return "将写入 \(samples.count) 条 HRV sample（每天 1 条，围绕基准 \(hrvValueText) 波动）。时间范围：\(rangeText)。档位：\(hrvRequest.preset.title)。"
    }

    var restingHeartRateScheduleSummary: String {
        let samples = restingHeartRateRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请至少生成 1 天，且静息心率大于 0。"
        }

        if samples.count == 1 {
            return "今天将写入 1 条静息心率 sample。记录时间：\(Self.dateTimeFormatter.string(from: last.date))。基准约 \(restingHeartRateRequest.averageBeatsPerMinute) 次/分。"
        }

        let rangeText = "\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
        return "将写入 \(samples.count) 条静息心率 sample（每天 1 条，围绕基准 \(restingHeartRateRequest.averageBeatsPerMinute) 次/分波动）。时间范围：\(rangeText)。"
    }

    var bmrScheduleSummary: String {
        let samples = bmrRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请至少生成 1 天，且每日 BMR 大于 0 千卡。"
        }

        let total = Int(samples.reduce(0) { $0 + $1.kilocalories }.rounded())
        let rangeText = "\(Self.dateFormatter.string(from: first.interval.start)) 到 \(Self.dateFormatter.string(from: last.interval.start))"
        return "将写入 \(samples.count) 条 BMR sample（每天 1 条，围绕 \(bmrRequest.averageKilocaloriesPerDay) 千卡波动），合计约 \(total) 千卡。时间范围：\(rangeText)。"
    }

    var workoutScheduleSummary: String {
        let sessions = workoutRequest.makeSessions(calendar: calendar)
        guard let first = sessions.first, let last = sessions.last else {
            return "当前范围没有锻炼记录，请增加覆盖天数，并设置每周锻炼 1–7 天、每天 1–5 次。"
        }

        let totalKilocalories = Int(sessions.reduce(0) { $0 + $1.kilocalories }.rounded())
        let rangeText = "\(Self.dateFormatter.string(from: first.start)) 到 \(Self.dateFormatter.string(from: last.end))"
        return "每周锻炼 \(workoutRequest.workoutsPerWeek) 天，每个锻炼日 \(workoutRequest.workoutsPerDay) 次。将写入 \(sessions.count) 次锻炼，总计约 \(totalKilocalories) 千卡。时间范围：\(rangeText)。"
    }

    var workoutBreakdown: String {
        let sessions = workoutRequest.makeSessions(calendar: calendar)
        guard !sessions.isEmpty else {
            return "暂无锻炼记录"
        }

        let counts = sessions.reduce(into: [WorkoutKind: Int]()) { partialResult, session in
            partialResult[session.kind, default: 0] += 1
        }

        return WorkoutKind.allCases
            .filter { counts[$0, default: 0] > 0 }
            .map { "\($0.title) \(counts[$0, default: 0]) 次" }
            .joined(separator: " · ")
    }

    var stepScheduleSummary: String {
        let sessions = stepRequest.makeSessions(calendar: calendar)
        guard let first = sessions.first?.samples.first?.interval.start,
              let last = sessions.last?.samples.last?.interval.end else {
            return "请至少生成 1 天，且日均步数大于 0。"
        }

        let totalSteps = sessions.reduce(0) { $0 + $1.totalSteps }
        let sampleCount = sessions.reduce(0) { $0 + $1.sampleCount }
        let rangeText = "\(Self.dateFormatter.string(from: first)) 到 \(Self.dateFormatter.string(from: last))"
        return "将写入 \(sessions.count) 天、共 \(sampleCount) 条 sample，总计约 \(totalSteps) 步。时间范围：\(rangeText)。"
    }

    var menstrualScheduleSummary: String {
        let samples = menstrualRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请检查天数、周期长度和经期长度。"
        }

        let cycleCount = samples.filter(\.isCycleStart).count
        let rangeText = "\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
        return "将写入 \(cycleCount) 个周期、共 \(samples.count) 天经期记录。时间范围：\(rangeText)。"
    }

    var bodyTemperatureScheduleSummary: String {
        let samples = bodyTemperatureRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请至少生成 1 天，且体温大于 0°C。"
        }

        let rangeText = "\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
        return "将写入 \(samples.count) 条体温 sample（每天 1 条，围绕 \(format(bodyTemperatureRequest.baselineDegreesCelsius))°C 波动）。时间范围：\(rangeText)。"
    }

    var weightScheduleSummary: String {
        let samples = weightRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "请至少生成 1 天，且体重大于 0 kg。"
        }

        let rangeText = "\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
        return "将写入 \(samples.count) 条体重 sample（每天 1 条，围绕 \(format(weightRequest.baselineKilograms)) kg 波动）。时间范围：\(rangeText)。"
    }

    var waterScheduleSummary: String {
        "将写入 \(waterRequest.days) 条喝水记录，每天 1 条，每条 \(waterRequest.milliliters) 毫升。\(waterDateRangeText(for: waterRequest))。"
    }

    var clearConfirmationMessage: String {
        switch selectedMode {
        case .hrv:
            return "会删除当前时间范围内、由本 app 写入的 HRV 数据。不会影响其他来源的 HRV 记录。\(hrvRequestRangeText)"
        case .restingHeartRate:
            return "会删除当前时间范围内、由本 app 写入的静息心率数据。不会影响其他来源的静息心率记录。\(restingHeartRateRequestRangeText)"
        case .bmr:
            return "会删除当前时间范围内、由本 app 写入的 BMR 数据。不会影响其他来源的基础能量记录。\(bmrRequestRangeText)"
        case .workout:
            return "会删除当前时间范围内、由本 app 写入的锻炼记录。不会影响其他来源的运动数据。\(workoutRequestRangeText)"
        case .steps:
            return "会删除当前时间范围内、由本 app 写入的步数记录。不会影响其他来源的步数数据。\(stepRequestRangeText)"
        case .menstrual:
            return "会删除当前时间范围内、由本 app 写入的经期记录。不会影响其他来源的经期数据。\(menstrualRequestRangeText)"
        case .bodyTemperature:
            return "会删除当前时间范围内、由本 app 写入的体温记录。不会影响其他来源的体温数据。\(bodyTemperatureRequestRangeText)"
        case .weight:
            return "会删除当前时间范围内、由本 app 写入的体重记录。不会影响其他来源的体重数据。\(weightRequestRangeText)"
        case .water:
            return "会删除所选日期内由本 app 写入的喝水记录。\(waterDateRangeText(for: waterRequest))。"
        case .wristTemperature:
            return "手腕温度是 HealthKit 只读类型，本 app 不会生成或删除这类数据。"
        default:
            return "会删除当前时间范围内、由本 app 写入的 sleepAnalysis 数据。不会影响其他来源的睡眠记录。\(sleepRequestRangeText)"
        }
    }

    func setSelectedMode(_ mode: HealthDataMode) {
        selectedMode = mode
        if mode == .hrv {
            hrvRequest.recordDate = calendar.startOfDay(for: now())
        }
        if mode == .restingHeartRate {
            restingHeartRateRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .bmr {
            bmrRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .workout {
            workoutRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .steps {
            stepRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .menstrual {
            menstrualRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .bodyTemperature {
            bodyTemperatureRequest.endDate = calendar.startOfDay(for: now())
        }
        if mode == .weight {
            weightRequest.endDate = calendar.startOfDay(for: now())
        }
        authorizationState = healthStore.authorizationStatus(for: mode)
        statusMessage = nil
    }

    func refreshAuthorizationState() {
        authorizationState = healthStore.authorizationStatus(for: selectedMode)
    }

    func apply(_ preset: QuickPreset) {
        preset.apply(to: &request, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: HRVRangePreset) {
        preset.apply(to: &hrvRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: RestingHeartRatePreset) {
        preset.apply(to: &restingHeartRateRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: BMRPreset) {
        preset.apply(to: &bmrRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: WorkoutPreset) {
        preset.apply(to: &workoutRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: StepPreset) {
        preset.apply(to: &stepRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func apply(_ preset: MenstrualPreset) {
        preset.apply(to: &menstrualRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func applyBodyTemperature(_ preset: BodyMeasurementPreset) {
        preset.apply(to: &bodyTemperatureRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func applyWeight(_ preset: BodyMeasurementPreset) {
        preset.apply(to: &weightRequest, calendar: calendar, now: now())
        statusMessage = nil
    }

    func setGenerationYears(_ years: GenerationYears, for modes: [HealthDataMode]) {
        func dayCount(endingOn date: Date) -> Int {
            years.dayCount(endingOn: date, calendar: calendar)
        }

        for mode in modes {
            switch mode {
            case .sleep:
                request.nights = dayCount(endingOn: request.sleepDate)
            case .hrv:
                hrvRequest.days = dayCount(endingOn: currentHRVRequest.recordDate)
            case .restingHeartRate:
                restingHeartRateRequest.days = dayCount(endingOn: restingHeartRateRequest.endDate)
            case .bmr:
                bmrRequest.days = dayCount(endingOn: bmrRequest.endDate)
            case .workout:
                workoutRequest.days = dayCount(endingOn: workoutRequest.endDate)
            case .steps:
                stepRequest.days = dayCount(endingOn: stepRequest.endDate)
            case .menstrual:
                menstrualRequest.days = dayCount(endingOn: menstrualRequest.endDate)
            case .bodyTemperature:
                bodyTemperatureRequest.days = dayCount(endingOn: bodyTemperatureRequest.endDate)
            case .weight:
                weightRequest.days = dayCount(endingOn: weightRequest.endDate)
            case .water:
                waterRequest.days = dayCount(endingOn: waterRequest.endDate)
            case .wristTemperature:
                break
            }
        }

        statusMessage = nil
    }

    func requestHealthAccess() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        defer { isWorking = false }

        do {
            authorizationState = try await healthStore.requestAuthorization(for: selectedMode)
            if selectedMode == .wristTemperature {
                statusMessage = "已请求手腕温度读取权限。出于隐私保护，HealthKit 不会向 app 返回用户是否同意读取；该类型仍不能写入。"
            } else {
                statusMessage = authorizationState.isAuthorized ? "Health 写入权限已就绪。" : "Health 写入权限仍未开启。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: selectedMode)
            statusMessage = error.localizedDescription
        }
    }

    func requestAllHealthAccess() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await healthStore.requestAuthorizationForAll()
            authorizationState = healthStore.authorizationStatus(for: selectedMode)
            statusMessage = "已一次性请求全部可写模块权限，并请求手腕温度读取权限。最终授权项以系统 Health 授权页中的选择为准。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: selectedMode)
            statusMessage = error.localizedDescription
        }
    }

    func generateAllData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = "正在请求权限并生成全部可写模块…"
        defer { isWorking = false }

        do {
            try await healthStore.requestAuthorizationForAll()
        } catch {
            authorizationState = healthStore.authorizationStatus(for: selectedMode)
            statusMessage = "批量授权失败，尚未开始生成：\(error.localizedDescription)"
            return
        }

        var outcomes: [BatchGenerationOutcome] = []
        outcomes.append(await runBatchItem(title: "睡眠") {
            let result = try await self.healthStore.writeSleepData(for: self.request)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "HRV") {
            let result = try await self.healthStore.writeHRVData(for: self.currentHRVRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "静息心率") {
            let result = try await self.healthStore.writeRestingHeartRateData(for: self.restingHeartRateRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "BMR") {
            let result = try await self.healthStore.writeBMRData(for: self.bmrRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "锻炼") {
            let result = try await self.healthStore.writeWorkoutData(for: self.workoutRequest)
            return "\(result.workoutCount) 次"
        })
        outcomes.append(await runBatchItem(title: "步数") {
            let result = try await self.healthStore.writeStepData(for: self.stepRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "经期") {
            let result = try await self.healthStore.writeMenstrualData(for: self.menstrualRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "体温") {
            let result = try await self.healthStore.writeBodyTemperatureData(for: self.bodyTemperatureRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: "体重") {
            let result = try await self.healthStore.writeWeightData(for: self.weightRequest)
            return "\(result.sampleCount) 条"
        })
        outcomes.append(await runBatchItem(title: HealthDataMode.water.title) {
            let result = try await self.healthStore.writeWaterData(for: self.waterRequest)
            return "\(result.sampleCount) 条"
        })

        authorizationState = healthStore.authorizationStatus(for: selectedMode)
        let successes = outcomes.filter(\.isSuccess).map(\.message)
        let failures = outcomes.filter { !$0.isSuccess }.map(\.message)
        var message = "一键生成完成。成功 \(successes.count)/\(outcomes.count) 个可写模块：\(successes.joined(separator: "；"))。手腕温度因 HealthKit 只读已跳过。"
        if !failures.isEmpty {
            message += " 失败：\(failures.joined(separator: "；"))。"
        }
        statusMessage = message
    }

    func performPrimaryAction() async {
        switch selectedMode {
        case .sleep:
            await generateSleepData()
        case .hrv:
            await writeHRVData()
        case .restingHeartRate:
            await generateRestingHeartRateData()
        case .bmr:
            await generateBMRData()
        case .workout:
            await generateWorkoutData()
        case .steps:
            await generateStepData()
        case .menstrual:
            await generateMenstrualData()
        case .bodyTemperature:
            await generateBodyTemperatureData()
        case .wristTemperature:
            await requestHealthAccess()
        case .weight:
            await generateWeightData()
        case .water:
            await performWaterAction { request in
                let result = try await healthStore.writeWaterData(for: request)
                return "已写入 \(result.sampleCount) 条喝水记录，每条 \(request.milliliters) 毫升。批次 ID：\(result.batchID.prefix(8))。"
            }
        }
    }

    func deleteCurrentRangeData() async {
        switch selectedMode {
        case .hrv:
            await deleteHRVData()
        case .restingHeartRate:
            await deleteRestingHeartRateData()
        case .bmr:
            await deleteBMRData()
        case .workout:
            await deleteWorkoutData()
        case .steps:
            await deleteStepData()
        case .menstrual:
            await deleteMenstrualData()
        case .bodyTemperature:
            await deleteBodyTemperatureData()
        case .weight:
            await deleteWeightData()
        case .water:
            await performWaterAction { request in
                let result = try await healthStore.deleteGeneratedWaterData(for: request)
                if result.deletedSampleCount == 0 {
                    return "所选日期内没有找到由本 app 写入的喝水记录。"
                }
                return "已删除 \(result.deletedSampleCount) 条喝水记录。"
            }
        case .wristTemperature:
            return
        default:
            await deleteSleepData()
        }
    }

    func generateSleepData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .sleep)

            let result = try await healthStore.writeSleepData(for: request)
            statusMessage = "已写入 \(result.sessionCount) 晚睡眠（\(result.sampleCount) 条 sample）。\(sleepRequestRangeText)。阶段汇总：\(stageSummary)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .sleep)
            statusMessage = error.localizedDescription
        }
    }

    func writeHRVData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .hrv)

            let result = try await healthStore.writeHRVData(for: currentHRVRequest)
            if result.sampleCount == 1 {
                statusMessage = "已写入今天的 HRV（1 条 sample）。记录时间：\(Self.dateTimeFormatter.string(from: result.lastDate))。基准：\(Int(result.baselineMilliseconds)) ms。"
            } else {
                let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
                statusMessage = "已写入 \(result.sampleCount) 条 HRV sample（围绕基准 \(Int(result.baselineMilliseconds)) ms 波动）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .hrv)
            statusMessage = error.localizedDescription
        }
    }

    func generateWorkoutData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .workout)

            let result = try await healthStore.writeWorkoutData(for: workoutRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstStart)) 到 \(Self.dateFormatter.string(from: result.lastEnd))"
            statusMessage = "已写入 \(result.workoutCount) 次锻炼（总计约 \(Int(result.totalKilocalories.rounded())) 千卡）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .workout)
            statusMessage = error.localizedDescription
        }
    }

    func deleteWorkoutData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .workout)

            let result = try await healthStore.deleteGeneratedWorkoutData(for: workoutRequest)
            if result.deletedWorkoutCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的锻炼记录。\(workoutRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedWorkoutCount) 次锻炼记录。\(workoutRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .workout)
            statusMessage = error.localizedDescription
        }
    }

    func deleteHRVData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .hrv)

            let result = try await healthStore.deleteGeneratedHRVData(for: currentHRVRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的 HRV 数据。\(hrvRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条 HRV sample。\(hrvRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .hrv)
            statusMessage = error.localizedDescription
        }
    }

    func generateRestingHeartRateData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .restingHeartRate)

            let result = try await healthStore.writeRestingHeartRateData(for: restingHeartRateRequest)
            if result.sampleCount == 1 {
                statusMessage = "已写入今天的静息心率（1 条 sample）。记录时间：\(Self.dateTimeFormatter.string(from: result.lastDate))。基准：\(result.baselineBeatsPerMinute) 次/分。"
            } else {
                let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
                statusMessage = "已写入 \(result.sampleCount) 条静息心率 sample（围绕基准 \(result.baselineBeatsPerMinute) 次/分波动）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .restingHeartRate)
            statusMessage = error.localizedDescription
        }
    }

    func deleteRestingHeartRateData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .restingHeartRate)

            let result = try await healthStore.deleteGeneratedRestingHeartRateData(for: restingHeartRateRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的静息心率记录。\(restingHeartRateRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条静息心率 sample。\(restingHeartRateRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .restingHeartRate)
            statusMessage = error.localizedDescription
        }
    }

    func generateBMRData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .bmr)

            let result = try await healthStore.writeBMRData(for: bmrRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
            statusMessage = "已写入 \(result.sampleCount) 条 BMR sample（每日基准 \(result.baselineKilocaloriesPerDay) 千卡，合计约 \(Int(result.totalKilocalories.rounded())) 千卡）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .bmr)
            statusMessage = error.localizedDescription
        }
    }

    func deleteBMRData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .bmr)

            let result = try await healthStore.deleteGeneratedBMRData(for: bmrRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的 BMR 数据。\(bmrRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条 BMR sample。\(bmrRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .bmr)
            statusMessage = error.localizedDescription
        }
    }

    func generateStepData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .steps)

            let result = try await healthStore.writeStepData(for: stepRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstStart)) 到 \(Self.dateFormatter.string(from: result.lastEnd))"
            statusMessage = "已写入 \(result.dayCount) 天步数（\(result.sampleCount) 条 sample，总计约 \(result.totalSteps) 步）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .steps)
            statusMessage = error.localizedDescription
        }
    }

    func deleteStepData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .steps)

            let result = try await healthStore.deleteGeneratedStepData(for: stepRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的步数记录。\(stepRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条步数 sample。\(stepRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .steps)
            statusMessage = error.localizedDescription
        }
    }

    func generateMenstrualData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .menstrual)

            let result = try await healthStore.writeMenstrualData(for: menstrualRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
            statusMessage = "已写入 \(result.cycleCount) 个周期、共 \(result.sampleCount) 天经期记录。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .menstrual)
            statusMessage = error.localizedDescription
        }
    }

    func deleteMenstrualData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .menstrual)

            let result = try await healthStore.deleteGeneratedMenstrualData(for: menstrualRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的经期记录。\(menstrualRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 天经期记录。\(menstrualRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .menstrual)
            statusMessage = error.localizedDescription
        }
    }

    func generateBodyTemperatureData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .bodyTemperature)

            let result = try await healthStore.writeBodyTemperatureData(for: bodyTemperatureRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
            statusMessage = "已写入 \(result.sampleCount) 条体温 sample（基准 \(format(result.baselineDegreesCelsius))°C）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .bodyTemperature)
            statusMessage = error.localizedDescription
        }
    }

    func deleteBodyTemperatureData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .bodyTemperature)

            let result = try await healthStore.deleteGeneratedBodyTemperatureData(for: bodyTemperatureRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的体温记录。\(bodyTemperatureRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条体温 sample。\(bodyTemperatureRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .bodyTemperature)
            statusMessage = error.localizedDescription
        }
    }

    func generateWeightData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .weight)

            let result = try await healthStore.writeWeightData(for: weightRequest)
            let rangeText = "\(Self.dateFormatter.string(from: result.firstDate)) 到 \(Self.dateFormatter.string(from: result.lastDate))"
            statusMessage = "已写入 \(result.sampleCount) 条体重 sample（基准 \(format(result.baselineKilograms)) kg）。时间范围：\(rangeText)。批次 ID：\(result.batchID.prefix(8))。"
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .weight)
            statusMessage = error.localizedDescription
        }
    }

    func deleteWeightData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .weight)

            let result = try await healthStore.deleteGeneratedWeightData(for: weightRequest)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的体重记录。\(weightRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条体重 sample。\(weightRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .weight)
            statusMessage = error.localizedDescription
        }
    }

    func deleteSleepData() async {
        guard !isWorking else {
            return
        }

        isWorking = true
        statusMessage = nil
        defer { isWorking = false }

        do {
            try await ensureAuthorization(for: .sleep)

            let result = try await healthStore.deleteGeneratedSleepData(for: request)
            if result.deletedSampleCount == 0 {
                statusMessage = "当前范围内没有找到由本 app 写入的 sleep data。\(sleepRequestRangeText)。"
            } else {
                statusMessage = "已删除 \(result.deletedSampleCount) 条 sleep sample。\(sleepRequestRangeText)。"
            }
        } catch {
            authorizationState = healthStore.authorizationStatus(for: .sleep)
            statusMessage = error.localizedDescription
        }
    }

    private func performWaterAction(_ action: (WaterGenerationRequest) async throws -> String) async {
        guard !isWorking else {
            return
        }

        let request = waterRequest
        isWorking = true
        statusMessage = nil
        defer {
            refreshAuthorizationState()
            isWorking = false
        }

        do {
            try await ensureAuthorization(for: .water)
            let result = try await action(request)
            statusMessage = "\(result)\(waterDateRangeText(for: request))。"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func runBatchItem(
        title: String,
        operation: () async throws -> String
    ) async -> BatchGenerationOutcome {
        do {
            let detail = try await operation()
            return BatchGenerationOutcome(isSuccess: true, message: "\(title) \(detail)")
        } catch {
            return BatchGenerationOutcome(isSuccess: false, message: "\(title)（\(error.localizedDescription)）")
        }
    }

    private func ensureAuthorization(for mode: HealthDataMode) async throws {
        if !authorizationState.isAuthorized || selectedMode != mode {
            authorizationState = try await healthStore.requestAuthorization(for: mode)
        }

        guard authorizationState.isAuthorized else {
            throw HealthStoreError.authorizationRequired
        }
    }

    private var currentHRVRequest: HRVWriteRequest {
        var request = hrvRequest
        request.recordDate = calendar.startOfDay(for: now())
        return request
    }

    private var sleepRequestRangeText: String {
        let sessions = request.makeSessions(calendar: calendar)
        guard let first = sessions.first, let last = sessions.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateTimeFormatter.string(from: first.bedtime)) 到 \(Self.dateTimeFormatter.string(from: last.wakeTime))"
    }

    private var hrvRequestRangeText: String {
        let samples = currentHRVRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
    }

    private var restingHeartRateRequestRangeText: String {
        let samples = restingHeartRateRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
    }

    private var bmrRequestRangeText: String {
        let samples = bmrRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.interval.start)) 到 \(Self.dateFormatter.string(from: last.interval.start))"
    }

    private var workoutRequestRangeText: String {
        let sessions = workoutRequest.makeSessions(calendar: calendar)
        guard let first = sessions.first, let last = sessions.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.start)) 到 \(Self.dateFormatter.string(from: last.end))"
    }

    private var stepRequestRangeText: String {
        let sessions = stepRequest.makeSessions(calendar: calendar)
        guard let first = sessions.first?.samples.first?.interval.start,
              let last = sessions.last?.samples.last?.interval.end else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first)) 到 \(Self.dateFormatter.string(from: last))"
    }

    private var menstrualRequestRangeText: String {
        let samples = menstrualRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
    }

    private var bodyTemperatureRequestRangeText: String {
        let samples = bodyTemperatureRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
    }

    private var weightRequestRangeText: String {
        let samples = weightRequest.makeSamples(calendar: calendar)
        guard let first = samples.first, let last = samples.last else {
            return "时间范围：未知"
        }

        return "时间范围：\(Self.dateFormatter.string(from: first.date)) 到 \(Self.dateFormatter.string(from: last.date))"
    }

    private func waterDateRangeText(for request: WaterGenerationRequest) -> String {
        guard let range = request.dateRange(calendar: calendar) else {
            return "日期范围：未知"
        }

        return "日期范围：\(Self.dateFormatter.string(from: range.start)) 到 \(Self.dateFormatter.string(from: request.endDate))"
    }

    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }()

    private static func durationText(minutes: Int) -> String {
        guard minutes > 0 else {
            return "0 分钟"
        }

        let hours = minutes / 60
        let remainingMinutes = minutes % 60

        if hours == 0 {
            return "\(remainingMinutes) 分钟"
        }

        if remainingMinutes == 0 {
            return "\(hours) 小时"
        }

        return "\(hours) 小时 \(remainingMinutes) 分钟"
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }
}

private struct BatchGenerationOutcome {
    let isSuccess: Bool
    let message: String
}
