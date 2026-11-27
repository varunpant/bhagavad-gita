//
//  RotationUITests.swift
//  GitaUITests
//

import XCTest

// Rotation and orientation are iOS ideas; a Mac window has neither.
#if os(iOS)

/// Turning the device must never lose the reader's place.
///
/// The pager sizes each verse to its own width, so a new width leaves the
/// scroll offset part way into some other verse unless the reader puts it
/// back. Rotating, unfolding a Duo and resizing a window all go through the
/// same path; rotation is the one a test can drive.
@MainActor
final class RotationUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testRotatingKeepsTheVerse() throws {
        let app = XCUIApplication()
        // Two pages on its side, so the turned page has a leading page to be
        // on — one page is the default there, and centres like an upright one.
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish", "-twoPages"]
        app.launch()

        let reference = app.staticTexts["verseReference"]
        XCTAssertTrue(reference.waitForExistence(timeout: 15))

        // Somewhere other than the first verse, so "back at the start" cannot
        // pass for "kept its place".
        let next = app.buttons["Next verse"]
        for _ in 0 ..< 3 { next.tap() }
        let before = reference.label
        XCTAssertNotEqual(before, "1.1")

        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait, .landscapeRight, .portrait] {
            XCUIDevice.shared.orientation = orientation
            Thread.sleep(forTimeInterval: 1.2)
            XCTAssertEqual(reference.label, before, "lost the verse after turning to \(orientation.rawValue)")

            // The reference is the reader's *idea* of where it is; the page is
            // where it actually is. A pager left part way between two verses
            // keeps the right reference while showing half of each, so the
            // shloka's own position is checked too: centred on an upright
            // phone, on the leading page on one turned sideways.
            let shloka = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH 'Chapter ' AND label CONTAINS ', verse '"))
                .allElementsBoundByIndex
                .first { $0.isHittable }
            let screen = app.windows.firstMatch.frame
            let page = try XCTUnwrap(shloka, "no shloka on screen after turning to \(orientation.rawValue)")
            // By the window's shape, not the orientation asked for: the open
            // iPhone Duo's inner screen stays on its side whatever the test
            // requests, and it is the shape that decides the layout.
            if screen.height > screen.width {
                // Against the footer's reference, which is centred in the same
                // space the page is — not the window, which on a closed iPhone
                // Duo includes a column the system keeps for its own bars.
                XCTAssertEqual(page.frame.midX, reference.frame.midX, accuracy: 24,
                               "the page is off centre in an upright window")
            } else {
                XCTAssertLessThan(page.frame.midX, screen.midX,
                                  "the shloka is not on the leading page in a wide window")
                XCTAssertGreaterThan(page.frame.minX, screen.minX - 1,
                                     "the page is cut off at the leading edge")
            }
        }
    }
}
#endif
