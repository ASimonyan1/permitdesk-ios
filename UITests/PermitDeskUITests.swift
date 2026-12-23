import XCTest

final class PermitDeskUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        XCTAssertTrue(element("ticket.PD-1042").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ticket.refresh"].waitForExistence(timeout: 5))
    }

    func testBookmarkRoundTripAcrossTabs() {
        capture("01-Tickets")
        element("ticket.PD-1042").tap()
        let heading = element("ticket.detail.title")
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertEqual(heading.label, "Не горит фонарь у перехода")
        let toggle = app.buttons["ticket.bookmark.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "Добавить в закладки")
        capture("02-Detail")
        toggle.tap()
        waitForLabel("Убрать из закладок", on: toggle)
        app.navigationBars.buttons.firstMatch.tap()

        app.tabBars.buttons["Закладки"].tap()
        let saved = element("bookmark.PD-1042")
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertFalse(element("bookmark.PD-1041").exists)
        capture("03-Bookmarks")
        saved.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        waitForLabel("Добавить в закладки", on: toggle)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Здесь будут ваши закладки"].waitForExistence(timeout: 5))
        XCTAssertFalse(saved.exists)
    }

    func testStatusAndSearchApplyTogether() {
        app.buttons["status.progress"].tap()
        XCTAssertTrue(element("ticket.PD-1041").waitForExistence(timeout: 5))
        waitForRemoval(of: element("ticket.PD-1042"))

        // The number exists, but this request has the wrong status.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("1042")
        XCTAssertTrue(app.staticTexts["Ничего не найдено"].waitForExistence(timeout: 5))
        app.buttons["status.all"].tap()
        XCTAssertTrue(element("ticket.PD-1042").waitForExistence(timeout: 5))
        XCTAssertFalse(element("ticket.PD-1041").exists)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitForLabel(_ label: String, on element: XCUIElement) {
        let predicate = NSPredicate(format: "label == %@", label)
        expectation(for: predicate, evaluatedWith: element)
        waitForExpectations(timeout: 5)
    }

    private func waitForRemoval(of element: XCUIElement) {
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        waitForExpectations(timeout: 5)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
