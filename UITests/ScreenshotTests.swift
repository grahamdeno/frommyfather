import XCTest

/// Captures the five main screens with deterministic demo notes. Used by the simulator screenshot workflow.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testCaptureMainScreens() {
        capture(named: "01-today", arguments: ["-ScreenshotDemo"]) { app in
            XCTAssertTrue(
                app.buttons["Write a new note"].waitForExistence(timeout: 10)
                    || app.staticTexts["Write a new note"].waitForExistence(timeout: 2)
            )
        }

        capture(named: "02-writing-sheet", arguments: ["-ScreenshotDemo", "-ScreenshotWrite"]) { app in
            XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 10) || app.buttons["Cancel"].waitForExistence(timeout: 2))
        }

        capture(named: "03-notes", arguments: ["-ScreenshotDemo"]) { app in
            tapTab(app, "Notes")
            XCTAssertTrue(app.staticTexts["Notes"].waitForExistence(timeout: 10))
        }

        capture(named: "04-note-detail", arguments: ["-ScreenshotDemo", "-ScreenshotDetail"]) { app in
            tapTab(app, "Notes")
            XCTAssertTrue(
                app.buttons["Write back"].waitForExistence(timeout: 10)
                    || app.staticTexts["Write back"].waitForExistence(timeout: 2)
                    || app.buttons["Edit"].waitForExistence(timeout: 2)
            )
        }

        capture(named: "05-family", arguments: ["-ScreenshotDemo"]) { app in
            tapTab(app, "Family")
            XCTAssertTrue(app.staticTexts["Family"].waitForExistence(timeout: 10))
        }

        capture(named: "06-family-bottom", arguments: ["-ScreenshotDemo", "-ScreenshotFamilyScroll"]) { app in
            tapTab(app, "Family")
            XCTAssertTrue(app.staticTexts["Family"].waitForExistence(timeout: 10))
            app.swipeUp()
            app.swipeUp()
            XCTAssertTrue(
                app.staticTexts["What stays private"].waitForExistence(timeout: 4)
                    || app.buttons["Save Backup ZIP"].waitForExistence(timeout: 2)
                    || app.staticTexts["Save Backup ZIP"].waitForExistence(timeout: 2)
            )
        }

        capture(named: "07-settings", arguments: ["-ScreenshotDemo", "-ScreenshotSettings"]) { app in
            XCTAssertTrue(
                app.staticTexts["Settings"].waitForExistence(timeout: 10)
                    || app.buttons["Done"].waitForExistence(timeout: 2)
            )
            XCTAssertTrue(
                app.switches["Lock with Face ID"].waitForExistence(timeout: 4)
                    || app.switches["Lock with your passcode"].waitForExistence(timeout: 2)
                    || app.staticTexts["Lock with Face ID"].waitForExistence(timeout: 2)
            )
        }
    }

    private func tapTab(_ app: XCUIApplication, _ name: String) {
        let tab = app.tabBars.buttons[name]
        if tab.waitForExistence(timeout: 6) {
            tab.tap()
        } else {
            app.buttons[name].tap()
        }
    }

    private func capture(named name: String, arguments: [String], ready: (XCUIApplication) -> Void) {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        ready(app)
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"]
            ?? ProcessInfo.processInfo.environment["TEST_RUNNER_SCREENSHOT_DIR"]
        if let dir, !dir.isEmpty {
            let url = URL(fileURLWithPath: dir, isDirectory: true).appendingPathComponent("\(name).png")
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? shot.pngRepresentation.write(to: url)
        }
        app.terminate()
    }
}
