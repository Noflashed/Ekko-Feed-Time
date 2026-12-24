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
    let portion = app.staticTexts.matching(
      NSPredicate(format: "label ENDSWITH %@ OR label ENDSWITH %@", " rotation", " rotations")
    ).firstMatch
    let original = portion.label
    let amount = Int(original.split(separator: " ").first ?? "") ?? 1
    let increase = amount < 20
    let expected = "\(increase ? amount + 1 : amount - 1) rotations"
    XCTAssertTrue(app.buttons["Zippy"].exists)
    app.buttons["Zippy"].tap()
    for (x, y) in [(0.51, 0.27), (0.31, 0.39), (0.51, 0.43)] {
      app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
      let reaction = XCTAttachment(screenshot: app.screenshot())
      reaction.name = "Ekko reaction at \(x), \(y)"
      add(reaction)
    }
    feed.tap()
    XCTAssertTrue(app.buttons["Yum!"].waitForExistence(timeout: 2))
    XCTAssertTrue(feed.waitForExistence(timeout: 5))
    app.buttons["Settings"].tap()
    let add = app.buttons[increase ? "More rotations" : "Fewer rotations"]
    XCTAssertTrue(add.waitForExistence(timeout: 3))
    XCTAssertFalse(app.staticTexts["Demo mode"].exists)
    add.tap()
    let sound = app.switches["Sound effects"].firstMatch
    XCTAssertTrue(sound.exists)
    sound.tap()
    sound.tap()
    app.buttons["Close settings"].tap()
    XCTAssertTrue(app.staticTexts[expected].waitForExistence(timeout: 3))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts[expected].waitForExistence(timeout: 3))
    app.buttons["Settings"].tap()
    app.buttons[increase ? "Fewer rotations" : "More rotations"].tap()
    app.buttons["Close settings"].tap()
    XCTAssertTrue(app.staticTexts[original].waitForExistence(timeout: 3))
  }
}
