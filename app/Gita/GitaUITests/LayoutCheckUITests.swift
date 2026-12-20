//
//  LayoutCheckUITests.swift
//  GitaUITests
//

import XCTest

// Rotation and orientation are iOS ideas; a Mac window has neither.
#if os(iOS)

/// Design checks, not tests: each one puts a screen into a given shape and
/// writes what it sees to `app/design/appstore/raw/check-<name>.png`, for a
/// person to look at after a layout change. Not part of the suite — run by
/// name, on whichever simulator is in question.
@MainActor
final class LayoutCheckUITests: XCTestCase {
    private static let output: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("design/appstore/raw", isDirectory: true)

    override func setUp() async throws {
        try requireSimulator()
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    private func shoot(_ name: String, _ orientation: UIDeviceOrientation, _ arguments: [String],
                       until identifier: String? = nil) throws {
        XCUIDevice.shared.orientation = orientation
        Thread.sleep(forTimeInterval: 1.0)
        let app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash"] + arguments
        app.launch()
        if let identifier {
            XCTAssertTrue(app.descendants(matching: .any)[identifier].waitForExistence(timeout: 15))
        }
        Thread.sleep(forTimeInterval: 1.5)
        let device = UIDevice.current.name.replacingOccurrences(of: " ", with: "-")
        try XCUIScreen.showing().screenshot().pngRepresentation.write(
            to: Self.output.appendingPathComponent("check-\(device)-\(name).png"))
    }

    func testReaderPortrait() throws {
        try shoot("reader-portrait", .portrait, ["-startInEnglish", "-showWordByWord"], until: "verseReference")
    }

    func testReaderLandscape() throws {
        try shoot("reader-landscape", .landscapeLeft, ["-showWordByWord"], until: "verseReference")
    }

    func testReaderTwoPages() throws {
        try shoot("reader-two-pages", .landscapeLeft, ["-showWordByWord", "-twoPages"], until: "verseReference")
    }

    func testReaderTwoPagesEnglishXL() throws {
        try shoot("reader-two-pages-en-xl", .landscapeLeft,
                  ["-startInEnglish", "-showWordByWord", "-twoPages", "-forceTextSize", "extraLarge"],
                  until: "verseReference")
    }

    func testPanelBesideTwoPages() throws {
        try shoot("panel-beside-two-pages", .landscapeLeft,
                  ["-startInEnglish", "-twoPages", "-showWordByWord", "-openSettings"])
    }

    func testRailLandscape() throws {
        try shoot("rail-landscape", .landscapeLeft, ["-startInEnglish", "-openMenu"], until: "languageToggle")
    }

    func testContentsLandscape() throws {
        try shoot("contents-landscape", .landscapeLeft, ["-startInEnglish", "-openContents"])
    }

    func testProgressLandscape() throws {
        try shoot("progress-landscape", .landscapeLeft,
                  ["-startInEnglish", "-seedProgress", "-openProgressPanel"], until: "progress-chapter-1")
    }

    func testSearchLandscape() throws {
        try shoot("search-landscape", .landscapeLeft, ["-startInEnglish", "-openSearch"], until: "searchField")
    }

    func testWelcomeLandscape() throws {
        for page in [0, 1, 3, 5] {
            try shoot("welcome-\(page)-landscape", .landscapeLeft,
                      ["-startInEnglish", "-showWelcome", "-welcomePage", "\(page)"],
                      until: "welcomeAdvance")
        }
    }

    func testWelcomePortrait() throws {
        try shoot("welcome-3-portrait", .portrait,
                  ["-startInEnglish", "-showWelcome", "-welcomePage", "3"], until: "welcomeAdvance")
    }
}
#endif
