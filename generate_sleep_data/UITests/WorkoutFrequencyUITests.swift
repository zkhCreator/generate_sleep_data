/// Purpose:
/// UI regression coverage for configuring multiple synthetic workouts per day.
///
/// Responsibilities:
/// Verify daily limits, live summary updates, weekly-day independence, and preset
/// preservation through the real form. Save screenshots on supported iOS runtimes.
///
/// Non-Goals:
/// These tests do not authorize HealthKit or write/delete Health data.
import XCTest

final class WorkoutFrequencyUITests: XCTestCase {
    @MainActor
    func test_dailyFrequencyUpdatesSummaryAndSurvivesPresets() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        app.buttons["healthDataMode"].tap()
        app.buttons["锻炼"].tap()
        let weekPreset = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "最近 1 周")).firstMatch
        reveal(weekPreset, in: app, direction: .up)
        weekPreset.tap()

        let daily = app.steppers["workoutsPerDay"]
        reveal(daily.buttons["workoutsPerDay-Increment"], in: app, direction: .up)
        let summary = app.staticTexts["workoutScheduleSummary"]
        reveal(summary, in: app, direction: .up)
        XCTAssertTrue(summary.label.contains("将写入 4 次锻炼"))
        XCTAssertFalse(daily.buttons["workoutsPerDay-Decrement"].isEnabled)

        daily.buttons["workoutsPerDay-Increment"].tap()
        XCTAssertTrue(summary.label.contains("每个锻炼日 2 次"))
        XCTAssertTrue(summary.label.contains("将写入 8 次锻炼"))

        for _ in 0..<3 {
            daily.buttons["workoutsPerDay-Increment"].tap()
        }
        XCTAssertTrue(summary.label.contains("将写入 20 次锻炼"))
        XCTAssertFalse(daily.buttons["workoutsPerDay-Increment"].isEnabled)
        saveScreenshot(of: app, name: "daily-maximum-five")

        daily.buttons["workoutsPerDay-Decrement"].tap()
        daily.buttons["workoutsPerDay-Decrement"].tap()
        app.steppers["workoutsPerWeek"].buttons["workoutsPerWeek-Increment"].tap()
        XCTAssertTrue(summary.label.contains("每周锻炼 5 天"))
        XCTAssertTrue(summary.label.contains("每个锻炼日 3 次"))
        XCTAssertTrue(summary.label.contains("将写入 15 次锻炼"))

        reveal(weekPreset, in: app, direction: .down)
        weekPreset.tap()
        reveal(daily.buttons["workoutsPerDay-Increment"], in: app, direction: .up)
        reveal(summary, in: app, direction: .up)
        XCTAssertTrue(summary.label.contains("每周锻炼 4 天"))
        XCTAssertTrue(summary.label.contains("每个锻炼日 3 次"))
        XCTAssertTrue(summary.label.contains("将写入 12 次锻炼"))
        saveScreenshot(of: app, name: "daily-three-after-preset")
    }

    private enum ScrollDirection {
        case up
        case down
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, direction: ScrollDirection) {
        for _ in 0..<8 {
            if element.isHittable { return }
            let form = app.collectionViews.firstMatch
            let start = form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
            let endY: CGFloat
            switch direction {
            case .up: endY = 0.4
            case .down: endY = 0.9
            }
            let end = form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: endY))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        if !element.isHittable {
            print(app.debugDescription)
            saveScreenshot(of: app, name: "unreachable-control")
        }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }

    @MainActor
    private func saveScreenshot(of app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
