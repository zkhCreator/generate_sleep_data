/// Purpose:
/// Root SwiftUI screen for configuring and writing synthetic data into Health.
///
/// Responsibilities:
/// Present the mode switcher and mode-specific forms, surface authorization
/// state and wrist-temperature constraints, and trigger per-module or batch
/// authorization, generation, and deletion actions in the view model.
///
/// Non-Goals:
/// This file does not talk to HealthKit directly or own the date-calculation rules.
import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = SleepDataViewModel()
    @State private var isShowingDeleteConfirmation = false
    @State private var isShowingBatchYears = false
    @State private var isShowingModuleYears = false

    init() {}

    var body: some View {
        NavigationStack {
            Form {
                Section("数据类型") {
                    Picker("数据类型", selection: modeBinding) {
                        ForEach(HealthDataMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("healthDataMode")
                }

                Section("Health 权限") {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: viewModel.authorizationIconName)
                            .font(.title3)
                            .foregroundStyle(viewModel.authorizationTint)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(viewModel.authorizationTitle)
                                .font(.headline)
                            Text(viewModel.authorizationDescription)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button("仅授权当前模块") {
                        Task {
                            await viewModel.requestHealthAccess()
                        }
                    }
                    .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

                    Button("一键授权所有模块") {
                        Task {
                            await viewModel.requestAllHealthAccess()
                        }
                    }
                    .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
                }

                Section {
                    generationYearsControl("统一设置覆盖年数", isPresented: $isShowingBatchYears) { years in
                        viewModel.setGenerationYears(years, for: HealthDataMode.allCases)
                    }
                    .accessibilityIdentifier("batchGenerationYears")

                    Button {
                        Task {
                            await viewModel.generateAllData()
                        }
                    } label: {
                        if viewModel.isWorking {
                            HStack {
                                Spacer()
                                ProgressView()
                                Spacer()
                            }
                        } else {
                            Text("一键生成所有可写模块")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
                } header: {
                    Text("批量操作")
                } footer: {
                    Text("使用各模块当前参数依次生成。手腕温度为 Apple 限定的只读类型，会自动跳过；某个模块失败时仍会继续处理其余模块。")
                }

                if viewModel.showsSleepControls {
                    sleepSections
                }

                if viewModel.showsHRVControls {
                    hrvSections
                }

                if viewModel.showsRestingHeartRateControls {
                    restingHeartRateSections
                }

                if viewModel.showsBMRControls {
                    bmrSections
                }

                if viewModel.showsWorkoutControls {
                    workoutSections
                }

                if viewModel.showsStepControls {
                    stepSections
                }

                if viewModel.showsMenstrualControls {
                    menstrualSections
                }

                if viewModel.showsBodyTemperatureControls {
                    bodyTemperatureSections
                }

                if viewModel.showsWristTemperatureControls {
                    wristTemperatureSections
                }

                if viewModel.showsWeightControls {
                    weightSections
                }

                if viewModel.selectedMode == .water {
                    waterSections
                }

                if let statusMessage = viewModel.statusMessage {
                    Section("结果") {
                        Text(statusMessage)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle(viewModel.navigationTitle)
            .disabled(viewModel.isWorking)
        }
        .task {
            viewModel.refreshAuthorizationState()
        }
        .confirmationDialog(
            "清除当前范围数据？",
            isPresented: $isShowingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("清除", role: .destructive) {
                Task {
                    await viewModel.deleteCurrentRangeData()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(viewModel.clearConfirmationMessage)
        }
    }

    @ViewBuilder
    private var sleepSections: some View {
        Section("快速预设") {
            ForEach(QuickPreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                viewModel.sleepDateTitle,
                selection: sleepDateBinding,
                displayedComponents: [.date]
            )

            DatePicker(
                "上床时间",
                selection: bedtimeTimeBinding,
                displayedComponents: [.hourAndMinute]
            )

            moduleGenerationYearsControl

            Stepper(value: nightsBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("生成晚数", value: "\(viewModel.request.nights) 晚")
            }

            Stepper(value: sleepDurationBinding, in: 60...720, step: 15) {
                LabeledContent("睡眠时长", value: viewModel.sleepDurationText)
            }

            Stepper(value: sleepLatencyBinding, in: 0...90, step: 5) {
                LabeledContent("入睡耗时", value: viewModel.sleepLatencyText)
            }

            Stepper(value: overnightAwakeBinding, in: 0...120, step: 5) {
                LabeledContent("夜间清醒", value: viewModel.overnightAwakeText)
            }

            Text(viewModel.scheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sleepScheduleSummary")
        }

        Section("睡眠分期预览") {
            Text(viewModel.stageSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("每一晚会写入 1 条 inBed sample，再写入若干条 awake/core/deep/REM 分期 sample。清除入口只会删除当前范围内由本 app 写入的数据，不会生成或删除心率、血氧等其它健康数据。")
        }
    }

    @ViewBuilder
    private var hrvSections: some View {
        Section("快速预设") {
            ForEach(HRVRangePreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            Picker("HRV 档位", selection: hrvPresetBinding) {
                ForEach(HRVPreset.allCases) { preset in
                    Text(preset.segmentTitle).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            DatePicker(
                "记录时间",
                selection: hrvTimeBinding,
                displayedComponents: [.hourAndMinute]
            )

            moduleGenerationYearsControl

            Stepper(value: hrvDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.hrvRequest.days) 天")
            }

            LabeledContent("基准 HRV", value: viewModel.hrvValueText)

            Text(viewModel.hrvSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会按所选天数，每天写入 1 条 heartRateVariabilitySDNN sample（单位 ms），数值围绕所选档位的基准值逐日波动。清除入口只会删除当前范围内由本 app 写入的 HRV 数据。")
        }
    }

    @ViewBuilder
    private var restingHeartRateSections: some View {
        Section("快速预设") {
            ForEach(RestingHeartRatePreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: restingHeartRateEndDateBinding,
                displayedComponents: [.date]
            )

            DatePicker(
                "记录时间",
                selection: restingHeartRateTimeBinding,
                displayedComponents: [.hourAndMinute]
            )

            moduleGenerationYearsControl

            Stepper(value: restingHeartRateDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.restingHeartRateRequest.days) 天")
            }

            Stepper(value: averageRestingHeartRateBinding, in: 40...120) {
                LabeledContent("静息心率", value: "\(viewModel.restingHeartRateRequest.averageBeatsPerMinute) 次/分")
            }

            Text(viewModel.restingHeartRateScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会按所选天数，每天写入 1 条 restingHeartRate sample（单位 次/分），数值围绕设定的基准值逐日波动。清除入口只会删除当前范围内由本 app 写入的静息心率记录。")
        }
    }

    @ViewBuilder
    private var bmrSections: some View {
        Section("快速预设") {
            ForEach(BMRPreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: bmrEndDateBinding,
                displayedComponents: [.date]
            )

            moduleGenerationYearsControl

            Stepper(value: bmrDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.bmrRequest.days) 天")
            }

            Stepper(value: averageBMRBinding, in: 800...3000, step: 25) {
                LabeledContent("每日 BMR", value: "\(viewModel.bmrRequest.averageKilocaloriesPerDay) 千卡")
            }

            Text(viewModel.bmrScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会按所选天数，每天写入 1 条 basalEnergyBurned sample（单位 千卡），数值围绕设定的每日 BMR 轻微波动。清除入口只会删除当前范围内由本 app 写入的 BMR 记录。")
        }
    }

    @ViewBuilder
    private var workoutSections: some View {
        Section("快速预设") {
            ForEach(WorkoutPreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: workoutEndDateBinding,
                displayedComponents: [.date]
            )

            moduleGenerationYearsControl

            Stepper(value: workoutDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.workoutRequest.days) 天")
            }

            Stepper(value: workoutsPerWeekBinding, in: 1...7) {
                LabeledContent("每周锻炼", value: "\(viewModel.workoutRequest.workoutsPerWeek) 天")
            }
            .accessibilityIdentifier("workoutsPerWeek")

            Stepper(value: workoutsPerDayBinding, in: WorkoutGenerationRequest.workoutsPerDayRange) {
                LabeledContent("每天锻炼", value: "\(viewModel.workoutRequest.workoutsPerDay) 次")
            }
            .accessibilityIdentifier("workoutsPerDay")

            Text(viewModel.workoutScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("workoutScheduleSummary")
        }

        Section("锻炼类型分布") {
            Text(viewModel.workoutBreakdown)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会按每周锻炼天数和每天次数，在所选天数内自动轮换跑步 / 步行 / 骑行 / 力量训练 / 徒步 / 瑜伽 / 游泳等锻炼，并写入活动能量与距离。同一天的多次锻炼会错开时间。清除入口只会删除当前范围内由本 app 写入的锻炼记录。次数越多，写入所需时间越长。")
        }
    }

    @ViewBuilder
    private var stepSections: some View {
        Section("快速预设") {
            ForEach(StepPreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: stepEndDateBinding,
                displayedComponents: [.date]
            )

            moduleGenerationYearsControl

            Stepper(value: stepDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.stepRequest.days) 天")
            }

            Stepper(value: averageStepsBinding, in: 1000...30000, step: 500) {
                LabeledContent("日均步数", value: "\(viewModel.stepRequest.averageStepsPerDay) 步")
            }

            Text(viewModel.stepScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会在所选天数内，按日均步数生成每天 08:00–22:00 的逐小时 stepCount sample（周末略微上调），并写入到 Apple Health。清除入口只会删除当前范围内由本 app 写入的步数记录。生成 1 年数据需要写入数千条 sample，过程可能需要数十秒。")
        }
    }

    @ViewBuilder
    private var menstrualSections: some View {
        Section("快速预设") {
            ForEach(MenstrualPreset.allCases) { preset in
                Button {
                    viewModel.apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: menstrualEndDateBinding,
                displayedComponents: [.date]
            )

            moduleGenerationYearsControl

            Stepper(value: menstrualDaysBinding, in: 7...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.menstrualRequest.days) 天")
            }

            Stepper(value: cycleLengthBinding, in: 21...35) {
                LabeledContent("周期长度", value: "\(viewModel.menstrualRequest.cycleLength) 天")
            }

            Stepper(value: periodLengthBinding, in: 2...10) {
                LabeledContent("经期长度", value: "\(viewModel.menstrualRequest.periodLength) 天")
            }

            Text(viewModel.menstrualScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            if viewModel.showsClearButton {
                Button(role: .destructive) {
                    isShowingDeleteConfirmation = true
                } label: {
                    Text(viewModel.clearButtonTitle)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
            }
        } footer: {
            Text("会按所选周期长度，在覆盖天数内生成多个经期，每天写入 1 条 menstrualFlow 记录（少量 / 中等 / 大量），并标记每个周期的第一天。周期与经期长度会逐周期轻微波动。清除入口只会删除当前范围内由本 app 写入的经期记录。")
        }
    }

    @ViewBuilder
    private var bodyTemperatureSections: some View {
        Section("快速预设") {
            ForEach(BodyMeasurementPreset.allCases) { preset in
                Button {
                    viewModel.applyBodyTemperature(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: bodyTemperatureEndDateBinding,
                displayedComponents: [.date]
            )

            DatePicker(
                "记录时间",
                selection: bodyTemperatureTimeBinding,
                displayedComponents: [.hourAndMinute]
            )

            moduleGenerationYearsControl

            Stepper(value: bodyTemperatureDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.bodyTemperatureRequest.days) 天")
            }

            Stepper(value: bodyTemperatureValueBinding, in: 34.0...42.0, step: 0.1) {
                LabeledContent(
                    "基准体温",
                    value: "\(viewModel.bodyTemperatureRequest.baselineDegreesCelsius.formatted(.number.precision(.fractionLength(1))))°C"
                )
            }

            Text(viewModel.bodyTemperatureScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            Button(role: .destructive) {
                isShowingDeleteConfirmation = true
            } label: {
                Text(viewModel.clearButtonTitle)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
        } footer: {
            Text("每天写入 1 条 bodyTemperature sample（单位 °C），并标记为用户录入。删除入口只删除当前范围内由本 app 写入的体温记录。")
        }
    }

    @ViewBuilder
    private var wristTemperatureSections: some View {
        Section("HealthKit 限制") {
            Label("手腕温度仅支持读取", systemImage: "lock.shield")
                .font(.headline)

            Text("Apple 将 appleSleepingWristTemperature 定义为只读类型。第三方 app 可以请求读取权限，但不能请求写入权限、伪造样本或删除 Apple Watch 记录。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button("申请读取手腕温度权限") {
                Task {
                    await viewModel.requestHealthAccess()
                }
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
        }
    }

    @ViewBuilder
    private var weightSections: some View {
        Section("快速预设") {
            ForEach(BodyMeasurementPreset.allCases) { preset in
                Button {
                    viewModel.applyWeight(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                        Text(preset.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        Section("生成参数") {
            DatePicker(
                "最后一天",
                selection: weightEndDateBinding,
                displayedComponents: [.date]
            )

            DatePicker(
                "记录时间",
                selection: weightTimeBinding,
                displayedComponents: [.hourAndMinute]
            )

            moduleGenerationYearsControl

            Stepper(value: weightDaysBinding, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.weightRequest.days) 天")
            }

            Stepper(value: weightValueBinding, in: 30.0...200.0, step: 0.5) {
                LabeledContent(
                    "基准体重",
                    value: "\(viewModel.weightRequest.baselineKilograms.formatted(.number.precision(.fractionLength(1)))) kg"
                )
            }

            Text(viewModel.weightScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)

            Button(role: .destructive) {
                isShowingDeleteConfirmation = true
            } label: {
                Text(viewModel.clearButtonTitle)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
        } footer: {
            Text("每天写入 1 条 bodyMass sample（单位 kg），并标记为用户录入。删除入口只删除当前范围内由本 app 写入的体重记录。")
        }
    }

    @ViewBuilder
    private var waterSections: some View {
        Section("生成参数") {
            DatePicker("最后一天", selection: $viewModel.waterRequest.endDate, displayedComponents: .date)
            DatePicker("记录时间", selection: $viewModel.waterRequest.sampleTime, displayedComponents: .hourAndMinute)

            moduleGenerationYearsControl

            Stepper(value: $viewModel.waterRequest.days, in: 1...GenerationYears.maximumDays) {
                LabeledContent("覆盖天数", value: "\(viewModel.waterRequest.days) 天")
            }
            .accessibilityIdentifier("waterDays")

            Stepper(value: $viewModel.waterRequest.milliliters, in: 50...5000, step: 50) {
                LabeledContent("每条水量", value: "\(viewModel.waterRequest.milliliters) 毫升")
            }
            .accessibilityIdentifier("waterMilliliters")

            Text(viewModel.waterScheduleSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("waterScheduleSummary")
        }
        .disabled(viewModel.isWorking)

        Section {
            Button {
                Task {
                    await viewModel.performPrimaryAction()
                }
            } label: {
                actionLabel
            }

            Button(role: .destructive) {
                isShowingDeleteConfirmation = true
            } label: {
                Text(viewModel.clearButtonTitle)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
        }
        .disabled(viewModel.isWorking || viewModel.authorizationState == .unavailable)
    }

    private var moduleGenerationYearsControl: some View {
        generationYearsControl("按年设置覆盖范围", isPresented: $isShowingModuleYears) { years in
            viewModel.setGenerationYears(years, for: [viewModel.selectedMode])
        }
        .accessibilityIdentifier("moduleGenerationYears")
    }

    private func generationYearsControl(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        apply: @escaping (GenerationYears) -> Void
    ) -> some View {
        Button {
            isPresented.wrappedValue = true
        } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible) {
            ForEach(GenerationYears.allCases, id: \.self) { years in
                Button("\(years.rawValue) 年") {
                    apply(years)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var actionLabel: some View {
        if viewModel.isWorking {
            HStack {
                Spacer()
                ProgressView()
                Spacer()
            }
        } else {
            Text(viewModel.primaryButtonTitle)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
        }
    }

    private var modeBinding: Binding<HealthDataMode> {
        Binding(
            get: { viewModel.selectedMode },
            set: { viewModel.setSelectedMode($0) }
        )
    }

    private var sleepDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.request.sleepDate },
            set: { viewModel.request.sleepDate = $0 }
        )
    }

    private var bedtimeTimeBinding: Binding<Date> {
        Binding(
            get: { viewModel.request.bedtimeTime },
            set: { viewModel.request.bedtimeTime = $0 }
        )
    }

    private var nightsBinding: Binding<Int> {
        Binding(
            get: { viewModel.request.nights },
            set: { viewModel.request.nights = $0 }
        )
    }

    private var sleepDurationBinding: Binding<Int> {
        Binding(
            get: { viewModel.request.sleepDurationMinutes },
            set: { viewModel.request.sleepDurationMinutes = $0 }
        )
    }

    private var sleepLatencyBinding: Binding<Int> {
        Binding(
            get: { viewModel.request.sleepLatencyMinutes },
            set: { viewModel.request.sleepLatencyMinutes = $0 }
        )
    }

    private var overnightAwakeBinding: Binding<Int> {
        Binding(
            get: { viewModel.request.overnightAwakeMinutes },
            set: { viewModel.request.overnightAwakeMinutes = $0 }
        )
    }

    private var hrvTimeBinding: Binding<Date> {
        Binding(
            get: { viewModel.hrvRequest.sampleTime },
            set: { viewModel.hrvRequest.sampleTime = $0 }
        )
    }

    private var hrvPresetBinding: Binding<HRVPreset> {
        Binding(
            get: { viewModel.hrvRequest.preset },
            set: { viewModel.hrvRequest.preset = $0 }
        )
    }

    private var hrvDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.hrvRequest.days },
            set: { viewModel.hrvRequest.days = $0 }
        )
    }

    private var restingHeartRateEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.restingHeartRateRequest.endDate },
            set: { viewModel.restingHeartRateRequest.endDate = $0 }
        )
    }

    private var restingHeartRateTimeBinding: Binding<Date> {
        Binding(
            get: { viewModel.restingHeartRateRequest.sampleTime },
            set: { viewModel.restingHeartRateRequest.sampleTime = $0 }
        )
    }

    private var restingHeartRateDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.restingHeartRateRequest.days },
            set: { viewModel.restingHeartRateRequest.days = $0 }
        )
    }

    private var averageRestingHeartRateBinding: Binding<Int> {
        Binding(
            get: { viewModel.restingHeartRateRequest.averageBeatsPerMinute },
            set: { viewModel.restingHeartRateRequest.averageBeatsPerMinute = $0 }
        )
    }

    private var bmrEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.bmrRequest.endDate },
            set: { viewModel.bmrRequest.endDate = $0 }
        )
    }

    private var bmrDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.bmrRequest.days },
            set: { viewModel.bmrRequest.days = $0 }
        )
    }

    private var averageBMRBinding: Binding<Int> {
        Binding(
            get: { viewModel.bmrRequest.averageKilocaloriesPerDay },
            set: { viewModel.bmrRequest.averageKilocaloriesPerDay = $0 }
        )
    }

    private var workoutEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.workoutRequest.endDate },
            set: { viewModel.workoutRequest.endDate = $0 }
        )
    }

    private var workoutDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.workoutRequest.days },
            set: { viewModel.workoutRequest.days = $0 }
        )
    }

    private var workoutsPerWeekBinding: Binding<Int> {
        Binding(
            get: { viewModel.workoutRequest.workoutsPerWeek },
            set: { viewModel.workoutRequest.workoutsPerWeek = $0 }
        )
    }

    private var workoutsPerDayBinding: Binding<Int> {
        Binding(
            get: { viewModel.workoutRequest.workoutsPerDay },
            set: { viewModel.workoutRequest.workoutsPerDay = $0 }
        )
    }

    private var stepEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.stepRequest.endDate },
            set: { viewModel.stepRequest.endDate = $0 }
        )
    }

    private var stepDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.stepRequest.days },
            set: { viewModel.stepRequest.days = $0 }
        )
    }

    private var averageStepsBinding: Binding<Int> {
        Binding(
            get: { viewModel.stepRequest.averageStepsPerDay },
            set: { viewModel.stepRequest.averageStepsPerDay = $0 }
        )
    }

    private var menstrualEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.menstrualRequest.endDate },
            set: { viewModel.menstrualRequest.endDate = $0 }
        )
    }

    private var menstrualDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.menstrualRequest.days },
            set: { viewModel.menstrualRequest.days = $0 }
        )
    }

    private var cycleLengthBinding: Binding<Int> {
        Binding(
            get: { viewModel.menstrualRequest.cycleLength },
            set: { viewModel.menstrualRequest.cycleLength = $0 }
        )
    }

    private var periodLengthBinding: Binding<Int> {
        Binding(
            get: { viewModel.menstrualRequest.periodLength },
            set: { viewModel.menstrualRequest.periodLength = $0 }
        )
    }

    private var bodyTemperatureEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.bodyTemperatureRequest.endDate },
            set: { viewModel.bodyTemperatureRequest.endDate = $0 }
        )
    }

    private var bodyTemperatureTimeBinding: Binding<Date> {
        Binding(
            get: { viewModel.bodyTemperatureRequest.sampleTime },
            set: { viewModel.bodyTemperatureRequest.sampleTime = $0 }
        )
    }

    private var bodyTemperatureDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.bodyTemperatureRequest.days },
            set: { viewModel.bodyTemperatureRequest.days = $0 }
        )
    }

    private var bodyTemperatureValueBinding: Binding<Double> {
        Binding(
            get: { viewModel.bodyTemperatureRequest.baselineDegreesCelsius },
            set: { viewModel.bodyTemperatureRequest.baselineDegreesCelsius = $0 }
        )
    }

    private var weightEndDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.weightRequest.endDate },
            set: { viewModel.weightRequest.endDate = $0 }
        )
    }

    private var weightTimeBinding: Binding<Date> {
        Binding(
            get: { viewModel.weightRequest.sampleTime },
            set: { viewModel.weightRequest.sampleTime = $0 }
        )
    }

    private var weightDaysBinding: Binding<Int> {
        Binding(
            get: { viewModel.weightRequest.days },
            set: { viewModel.weightRequest.days = $0 }
        )
    }

    private var weightValueBinding: Binding<Double> {
        Binding(
            get: { viewModel.weightRequest.baselineKilograms },
            set: { viewModel.weightRequest.baselineKilograms = $0 }
        )
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
