import XCTest

final class SelectionSmokeTests: XCTestCase {
    @MainActor
    func testClickingListRowShowsDetail() throws {
        let app = XCUIApplication()
        app.launch()
        app.activate()

        let anyRow = app.descendants(matching: .outlineRow).firstMatch
        XCTAssertTrue(anyRow.waitForExistence(timeout: 20), "界面未出现任何行")

        var target: XCUIElement?
        for row in app.descendants(matching: .outlineRow).allElementsBoundByIndex {
            if row.buttons["标记为完成"].exists || row.buttons["标记为未完成"].exists {
                target = row
                break
            }
        }
        guard let target else {
            XCTFail("未找到列表区域的任务行")
            return
        }

        target.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).click()

        let titleField = app.textFields["任务标题"]
        XCTAssertTrue(
            titleField.waitForExistence(timeout: 8),
            "点击任务行后详情面板未出现。UI 树:\n\(app.debugDescription)"
        )
    }
}
