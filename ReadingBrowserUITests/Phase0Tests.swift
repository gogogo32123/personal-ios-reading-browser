import XCTest

final class Phase0Tests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--phase0-fixture"]
        app.launch()
    }

    func testUpstreamFilterSubsetCompiles() {
        let label = app.staticTexts["filterStatusLabel"]
        let compiled = NSPredicate(format: "label BEGINSWITH 'PASS · compiled'")
        expectation(for: compiled, evaluatedWith: label)
        waitForExpectations(timeout: 40)
    }

    func testBPCUserscriptAndWKJavaScriptInjection() {
        app.buttons["jsCheckButton"].tap()
        let status = app.staticTexts["statusLabel"]
        let ran = NSPredicate(format: "label CONTAINS 'PASS · WKUserScript injection · PASS · BPC script'")
        expectation(for: ran, evaluatedWith: status)
        waitForExpectations(timeout: 20)
    }

    func testReaderExtractionFromFixture() {
        app.buttons["readerButton"].tap()
        let status = app.staticTexts["statusLabel"]
        let extracted = NSPredicate(format: "label CONTAINS 'PASS · reader extracted'")
        expectation(for: extracted, evaluatedWith: status)
        waitForExpectations(timeout: 10)
    }

    func testPersistentCookieSurvivesWebViewRecreationAndAppRelaunch() {
        app.buttons["cookieButton"].tap()
        let status = app.staticTexts["statusLabel"]
        let persisted = NSPredicate(format: "label CONTAINS 'PASS · persistent cookie visible'")
        expectation(for: persisted, evaluatedWith: status)
        waitForExpectations(timeout: 20)

        app.terminate()
        app.launchArguments = ["--phase0-fixture"]
        app.launch()
        expectation(for: persisted, evaluatedWith: app.staticTexts["statusLabel"])
        waitForExpectations(timeout: 20)
    }

    func testFixtureLoadsInWKWebView() {
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Local reading fixture"].waitForExistence(timeout: 10))
    }
}
