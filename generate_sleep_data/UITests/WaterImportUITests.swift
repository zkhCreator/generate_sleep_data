/// Purpose:
/// Verify that users can configure a drinking-water import from the main form.
///
/// Responsibilities:
/// Select the water mode, edit its daily and yearly ranges, and verify the
/// preview and deletion confirmation. Check the batch range in both the sleep
/// and water forms.
///
/// Non-Goals:
/// This test does not grant HealthKit permissions or change Health data.
import XCTest

final class WaterImportUITests: XCTestCase {
    @MainActor
    func test_waterModeUpdatesPreviewAndShowsScopedDeletion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        app.buttons["healthDataMode"].tap()
        app.buttons["喝水"].tap()
        XCTAssertTrue(app.navigationBars["喝水记录"].exists)

        let dayIncrement = app.steppers["waterDays"].buttons["waterDays-Increment"]
        reveal(dayIncrement, in: app)
        dayIncrement.tap()

        let volumeIncrement = app.steppers["waterMilliliters"].buttons["waterMilliliters-Increment"]
        reveal(volumeIncrement, in: app)
        volumeIncrement.tap()

        let summary = app.staticTexts["waterScheduleSummary"]
        reveal(summary, in: app)
        XCTAssertTrue(summary.label.contains("将写入 2 条喝水记录"))
        XCTAssertTrue(summary.label.contains("每条 300 毫升"))

        let deleteButton = app.buttons["删除本模块当前范围数据"]
        reveal(deleteButton, in: app)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "water-import-form"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        deleteButton.tap()
        let message = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "会删除所选日期内由本 app 写入的喝水记录")).firstMatch
        XCTAssertTrue(message.exists)
        let cancel = app.buttons["取消"]
        if cancel.exists {
            cancel.tap()
        } else {
            // A popover can omit its cancel button and dismiss on an outside tap.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        }
        XCTAssertFalse(message.exists)
    }

    @MainActor
    func test_yearRangesUpdateBatchAndWaterPreviews() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()

        let batchYears = app.buttons["batchGenerationYears"]
        reveal(batchYears, in: app)
        batchYears.tap()
        let threeYears = app.buttons["3 年"]
        XCTAssertTrue(threeYears.waitForExistence(timeout: 3))
        saveScreenshot(of: app, name: "batch-year-options")
        threeYears.tap()

        let sleepSummary = app.staticTexts["sleepScheduleSummary"]
        reveal(sleepSummary, in: app)
        XCTAssertTrue((1_095...1_096).contains { sleepSummary.label.contains("将写入 \($0) 晚") })

        let modePicker = app.buttons["healthDataMode"]
        reveal(modePicker, in: app, towardTop: true)
        modePicker.tap()
        app.buttons["喝水"].tap()
        XCTAssertTrue(app.navigationBars["喝水记录"].exists)

        let waterSummary = app.staticTexts["waterScheduleSummary"]
        reveal(waterSummary, in: app)
        XCTAssertTrue((1_095...1_096).contains { waterSummary.label.contains("将写入 \($0) 条喝水记录") })

        let moduleYears = app.buttons["moduleGenerationYears"]
        for years in 1...3 {
            reveal(moduleYears, in: app, towardTop: true)
            moduleYears.tap()
            app.buttons["\(years) 年"].tap()

            reveal(waterSummary, in: app)
            let days = years * 365
            XCTAssertTrue((days...days + 1).contains { waterSummary.label.contains("将写入 \($0) 条喝水记录") })
        }

        saveScreenshot(of: app, name: "water-three-year-preview")
    }

    private func saveScreenshot(of app: XCUIApplication, name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, towardTop: Bool = false) {
        let form = app.collectionViews.firstMatch
        for _ in 0..<8 {
            if element.exists && element.isHittable { return }
            let from = form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardTop ? 0.28 : 0.65))
            let to = form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardTop ? 0.72 : 0.4))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }
}
