//
//  PinchUITests.swift
//  GitaUITests
//

import XCTest

#if os(iOS)
/// A pinch changes the text size and never turns the page; a swipe after it
/// still turns exactly one page, squarely.
@MainActor
final class PinchUITests: XCTestCase {

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testPinchChangesSizeAndNotThePage() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish"]
        app.launch()

        let reference = app.staticTexts["verseReference"]
        XCTAssertTrue(reference.waitForExistence(timeout: 15))
        let next = app.buttons["Next verse"]
        for _ in 0 ..< 2 { next.tap() }
        let before = reference.label
        let size = app.descendants(matching: .any)["sizeIndicator"]
        XCTAssertEqual(size.value as? String, "1 of 4, Normal")

        // On the verse, as a reader would. Pinched on the whole window, the
        // fingers start out near its corners, and one lands on a footer
        // chevron and taps it.
        let page = try XCTUnwrap(shlokaOnScreen(app), "no shloka on screen")
        page.pinch(withScale: 2.2, velocity: 1.5)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(reference.label, before, "a pinch out turned the page")
        XCTAssertEqual(size.value as? String, "4 of 4, Largest")

        try XCTUnwrap(shlokaOnScreen(app)).pinch(withScale: 0.6, velocity: -1)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(reference.label, before, "a pinch in turned the page")
        // XCUITest's pinch scale is not the fingers' magnification — 2.2 has
        // measured near 3.9 — so each pinch is wide enough to reach an end.
        XCTAssertEqual(size.value as? String, "1 of 4, Normal")

        // One finger still turns one page, and lands on it squarely.
        try XCTUnwrap(shlokaOnScreen(app)).swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertNotEqual(reference.label, before, "a swipe after a pinch did not turn the page")
        let verse = try XCTUnwrap(shlokaOnScreen(app), "no shloka on screen after the swipe")
        XCTAssertEqual(verse.frame.midX, reference.frame.midX, accuracy: 24,
                       "the page is off centre after a pinch and a swipe")
    }

    /// On a phone on its side the footer offers two pages, and the switch
    /// puts the shloka on the leading page.
    func testTwoPageSwitchOnItsSide() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish"]
        app.launch()

        let spread = app.switches["spreadButton"]
        XCTAssertTrue(spread.waitForExistence(timeout: 15))
        XCTAssertEqual(spread.value as? String, "Off")
        spread.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(spread.value as? String, "On")

        let verse = try XCTUnwrap(shlokaOnScreen(app))
        XCTAssertLessThan(verse.frame.midX, app.windows.firstMatch.frame.midX,
                          "the shloka is not on the leading page")
    }

    /// The shloka of the verse on screen — the pages either side are built
    /// too, but are not hittable.
    private func shlokaOnScreen(_ app: XCUIApplication) -> XCUIElement? {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Chapter ' AND label CONTAINS ', verse '"))
            .allElementsBoundByIndex
            .first { $0.isHittable }
    }
}
#endif
