//
//  DuoUITests.swift
//  GitaUITests
//

import XCTest

#if os(iOS)
/// The iPhone Duo's two screens: on the front one the rail's buttons are the
/// system's column of controls, on the open one the rail is back.
///
/// Skipped on every device without a hinge. The pose is set here rather than
/// assumed, and put back to closed afterwards — the store capture expects the
/// phone folded.
@MainActor
final class DuoUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        try XCTSkipIf(XCUIDevice.shared.hinge == nil, "not an iPhone Duo")
        app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash"]
    }

    override func tearDown() async throws {
        XCUIDevice.shared.hinge?.angle = 0
    }

    private func launch(hinge angle: CGFloat) {
        XCUIDevice.shared.hinge?.angle = angle
        app.launch()
        XCTAssertTrue(app.buttons["Next verse"].waitForExistence(timeout: 10), "reader did not load")
    }

    /// A panel's control in the toolbar. SwiftUI's `Toggle` in a bar may be
    /// exposed as a button or a switch; either is the same control.
    private func control(_ label: String) -> XCUIElement {
        let button = app.buttons[label].firstMatch
        return button.exists ? button : app.switches[label].firstMatch
    }

    private func isOn(_ element: XCUIElement) -> Bool {
        element.isSelected || (element.value as? String) == "1"
    }

    // MARK: - Closed

    func testTheFrontScreenHasNoRailButItsButtonsAreTheSystemsControls() {
        launch(hinge: 0)
        XCTAssertFalse(app.buttons["menuButton"].isHittable, "the rail's menu button is still there")

        let window = app.windows.firstMatch.frame
        for label in ["Contents", "Search", "Bookmarks", "Progress", "Help", "Settings"] {
            let item = control(label)
            XCTAssertTrue(item.waitForExistence(timeout: 5), "\(label) is not in the system's controls")
            XCTAssertTrue(item.isHittable, "\(label) cannot be tapped")
            XCTAssertGreaterThan(item.frame.midX, window.maxX - 60,
                                 "\(label) is not in the column down the trailing edge")
        }
    }

    func testAPanelOpensAcrossThePageAndItsButtonIsSelected() {
        launch(hinge: 0)
        let contents = control("Contents")
        XCTAssertTrue(contents.waitForExistence(timeout: 5))
        XCTAssertFalse(isOn(contents), "selected before its panel is open")

        contents.tap()
        let chapter = app.buttons["chapter-1"]
        XCTAssertTrue(chapter.waitForExistence(timeout: 5), "the contents did not open")
        XCTAssertTrue(isOn(control("Contents")), "the open panel's button is not selected")
        // No 72pt gutter kept for a rail that is not on screen.
        XCTAssertLessThan(chapter.frame.minX, 40, "the panel is still inset for a rail")

        control("Contents").tap()
        XCTAssertFalse(chapter.waitForExistence(timeout: 2), "tapping it again did not close it")
    }

    func testSwitchingPanelsFromTheControls() {
        launch(hinge: 0)
        control("Contents").tap()
        XCTAssertTrue(app.buttons["chapter-1"].waitForExistence(timeout: 5))
        control("Settings").tap()
        XCTAssertTrue(app.buttons["Close settings"].waitForExistence(timeout: 5), "settings did not open")
        XCTAssertFalse(isOn(control("Contents")), "two panels are marked open")
    }

    func testSearchOpensFromTheControls() {
        launch(hinge: 0)
        control("Search").tap()
        XCTAssertTrue(app.buttons["searchClose"].waitForExistence(timeout: 5), "search did not open")
    }

    // MARK: - Open

    func testTheOpenScreenKeepsTheRail() {
        launch(hinge: .pi)
        let menu = app.buttons["menuButton"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertTrue(menu.isHittable, "the open screen lost its menu button")
        XCTAssertFalse(control("Help").isHittable, "the system's controls are on the open screen too")

        menu.tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "the rail did not open")
    }
}
#endif
