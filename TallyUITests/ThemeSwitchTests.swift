import XCTest

final class ThemeSwitchTests: XCTestCase {
    @MainActor
    func testSwitchThemesAndCapture() throws {
        let app = XCUIApplication()
        app.launch()
        app.activate()

        let settingsButton = app.buttons["设置"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 20), "设置按钮缺失")
        settingsButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()

        let business = app.buttons["theme-business"]
        XCTAssertTrue(business.waitForExistence(timeout: 15), "设置面板未出现")
        capture(app.screenshot(), name: "classic")

        business.click()
        sleep(1)
        capture(app.screenshot(), name: "business")

        let midnight = app.buttons["theme-midnight"]
        XCTAssertTrue(midnight.exists, "深色主题卡片缺失")
        midnight.click()
        sleep(1)
        capture(app.screenshot(), name: "midnight")

        let classic = app.buttons["theme-classic"]
        classic.click()
        sleep(1)
        capture(app.screenshot(), name: "classic_after")
    }

    private func capture(_ shot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
