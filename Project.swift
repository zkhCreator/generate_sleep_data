// Purpose:
// Tuist project definition for the Health data generator app.
//
// Responsibilities:
// Declare the iOS app and test targets, wire the HealthKit entitlement, and provide the
// privacy strings, signing settings, app display name, and export-compliance
// metadata required to write the supported samples into Apple Health.
//
// Non-Goals:
// This file does not describe runtime behavior or business logic.
import ProjectDescription

let developmentTeam = "8AGTSQVX42"
let displayName = "health 数据刷入"
let automaticSigningSettings: SettingsDictionary = [
    "CODE_SIGN_STYLE": "Automatic",
    "DEVELOPMENT_TEAM": .string(developmentTeam),
    "SWIFT_EMIT_LOC_STRINGS": "YES",
  ]
let deploymentTargets: DeploymentTargets = .iOS("17.0")

let project = Project(
    name: "generate_sleep_data",
    targets: [
        .target(
            name: "generate_sleep_data",
            destinations: .iOS,
            product: .app,
            bundleId: "com.laterwork.generate.health.data",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": .string(displayName),
                    "NSHealthShareUsageDescription": "需要读取你授权的 Health 数据，包括 Apple Watch 记录的睡眠手腕温度；HealthKit 不允许第三方 app 写入手腕温度。",
                    "NSHealthUpdateUsageDescription": "需要将生成的睡眠、HRV、静息心率、BMR、锻炼、步数、经期、体温、体重和喝水记录写入 Health，便于快速构造测试用健康记录。",
                    "ITSAppUsesNonExemptEncryption": .boolean(false),
                    "UILaunchScreen": [
                        "UIColorName": "",
                        "UIImageName": "",
                    ],
                ]
            ),
            sources: ["generate_sleep_data/Sources/**"],
            resources: ["generate_sleep_data/Resources/**"],
            entitlements: .file(path: "generate_sleep_data/generate_sleep_data.entitlements"),
            dependencies: [],
            settings: .settings(
                base: automaticSigningSettings
            )
        ),
        .target(
            name: "generate_sleep_dataTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "com.laterwork.generate.health.dataTests",
            deploymentTargets: deploymentTargets,
            infoPlist: .default,
            sources: ["generate_sleep_data/Tests/**"],
            resources: [],
            dependencies: [.target(name: "generate_sleep_data")],
            settings: .settings(
                base: automaticSigningSettings
            )
        ),
        .target(
            name: "generate_sleep_dataUITests",
            destinations: .iOS,
            product: .uiTests,
            bundleId: "com.laterwork.generate.health.dataUITests",
            deploymentTargets: deploymentTargets,
            infoPlist: .default,
            sources: ["generate_sleep_data/UITests/**"],
            dependencies: [.target(name: "generate_sleep_data")],
            settings: .settings(
                base: automaticSigningSettings
            )
        ),
    ]
)
