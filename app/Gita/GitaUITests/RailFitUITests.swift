//
//  RailFitUITests.swift
//  GitaUITests
//

import XCTest

#if os(iOS)
/// The rail reaches its foot on a phone on its side — on one page and on two —
/// and a panel opened beside two pages leaves the page dimmed and untouchable.
@MainActor
final class RailFitUITests: XCTestCase {

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    private func check(twoPages: Bool) throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1)
        let app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish"]
            + (twoPages ? ["-twoPages"] : [])
        app.launch()
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 15))

        let menu = app.buttons["menuButton"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        Thread.sleep(forTimeInterval: 1)

        // The rail scrolls on a phone on its side; drag it until the gear is
        // on screen, as a reader would.
        let window = app.windows.firstMatch.frame
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        let railX = app.buttons["Search"].frame.midX
        for _ in 0 ..< 4 where settings.frame.maxY > window.maxY - 20 {
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: railX, dy: window.height * 0.8))
                .press(forDuration: 0.05,
                       thenDragTo: origin.withOffset(CGVector(dx: railX, dy: window.height * 0.2)))
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertLessThanOrEqual(settings.frame.maxY, window.maxY, "Settings is on screen")
        settings.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(settings.isSelected, "and opens its panel when pressed")

        if twoPages {
            // The right-hand page, dimmed behind the panel: a tap does nothing.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(settings.isSelected, "a tap on the dimmed page closed the panel")
        }
    }

    func testRailReachesTheFootOnOnePage() throws { try check(twoPages: false) }
    func testRailReachesTheFootOnTwoPages() throws { try check(twoPages: true) }
}
#endif
