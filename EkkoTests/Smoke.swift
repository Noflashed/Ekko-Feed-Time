import XCTest

final class Smoke: XCTestCase {
  @MainActor func testMeal() {
    let app = XCUIApplication()
    // Keep foreground banners from covering the settings button during navigation.
    app.launchArguments = [
      "-notify", "NO", "-scheduledDay",
      String(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970),
    ]
    app.launch()
    let feed = app.buttons["Feed Time"]
    XCTAssertTrue(feed.waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Zippy"].exists)
    app.buttons["Zippy"].tap()
    for y in [0.27, 0.39, 0.48] {
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.51, dy: y)).tap()
    }
    feed.tap()
    XCTAssertTrue(app.buttons["Yum!"].waitForExistence(timeout: 2))
    XCTAssertTrue(feed.waitForExistence(timeout: 5))
    app.buttons["Settings"].tap()
    let add = app.buttons["More rotations"]
    XCTAssertTrue(add.waitForExistence(timeout: 3))
    XCTAssertFalse(app.staticTexts["Demo mode"].exists)
    add.tap()
    let sound = app.switches["Sound effects"].firstMatch
    XCTAssertTrue(sound.exists)
    sound.tap()
    sound.tap()
    app.buttons["Close settings"].tap()
    XCTAssertTrue(app.staticTexts["2 rotations"].waitForExistence(timeout: 3))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts["2 rotations"].waitForExistence(timeout: 3))
    app.buttons["Settings"].tap()
    app.buttons["Fewer rotations"].tap()
    app.buttons["Close settings"].tap()
  }
}
