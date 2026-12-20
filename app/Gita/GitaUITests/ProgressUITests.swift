//
//  ProgressUITests.swift
//  GitaUITests
//

import Foundation
import XCTest

/// The progress panel: reached from the rail, and a way back into the book.
@MainActor
final class ProgressUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        #if os(iOS)
        XCUIDevice.shared.orientation = .portrait
        #endif
        app = XCUIApplication()
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish", "-seedProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 10))
    }

    private func openProgress() {
        app.buttons["menuButton"].tap()
        app.buttons["Progress"].tap()
    }

    func testProgressOpensFromTheRailAndKeepsIt() {
        openProgress()
        XCTAssertTrue(app.buttons["progress-chapter-1"].waitForExistence(timeout: 5),
                      "progress did not open")
        // The rail stays put, keeping its own icon; the cross is the panel's.
        XCTAssertTrue(app.buttons["Progress"].exists, "the rail closed instead of staying")
        XCTAssertTrue(app.buttons["Close progress"].exists, "the panel has no way out")
    }

    func testEveryChapterIsListed() {
        openProgress()
        let first = app.buttons["progress-chapter-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        // The cards are a lazy grid: the last is only built once scrolled to.
        let last = app.buttons["progress-chapter-18"]
        for _ in 0..<8 where !last.exists { app.swipeUp() }
        XCTAssertTrue(last.exists, "chapter 18 never appeared")
    }

    /// Reset is the promise the confirmation dialog makes: progress goes,
    /// bookmarks stay.
    func testResetClearsProgressButKeepsBookmarks() {
        // Keep a verse first, so there is something that must survive.
        app.buttons["bookmarkButton"].tap()

        openProgress()
        let reset = app.buttons["resetProgress"]
        for _ in 0 ..< 12 where !reset.isHittable { app.swipeUp() }
        XCTAssertTrue(reset.waitForExistence(timeout: 3), "reset control never appeared")
        reset.tap()

        app.buttons["Reset"].tap()

        // Back to the top: reaching the reset control scrolled the chapter rows
        // out of the lazy stack, so they are not merely off screen — they are
        // not in the accessibility tree at all.
        let chapter = app.buttons["progress-chapter-1"]
        for _ in 0 ..< 14 where !chapter.exists { app.swipeDown() }

        // The ring is one accessibility element with its own label, so read the
        // cleared state off a chapter row instead.
        let cleared = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "0 of 47"), object: chapter
        )
        XCTAssertEqual(XCTWaiter().wait(for: [cleared], timeout: 5), .completed,
                       "progress was not cleared, showing \(chapter.label)")

        // And the bookmark is still there.
        app.buttons["Bookmarks"].tap()
        XCTAssertTrue(app.buttons["bookmark-1.1"].waitForExistence(timeout: 5),
                      "reset took the bookmarks with it")
    }

    /// Progress is a way back into the book, not just a statistic.
    func testChoosingAChapterMovesTheReaderAndClosesTheRail() {
        openProgress()
        XCTAssertTrue(app.buttons["progress-chapter-2"].waitForExistence(timeout: 5))
        app.buttons["progress-chapter-2"].tap()

        let reference = app.staticTexts["verseReference"]
        XCTAssertTrue(reference.waitForExistence(timeout: 5))
        let matched = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "2.1"), object: reference
        )
        XCTAssertEqual(XCTWaiter().wait(for: [matched], timeout: 5), .completed,
                       "reader did not move to 2.1, showing \(reference.label)")
        XCTAssertFalse(app.buttons["Close progress"].exists, "the panel stayed open")
    }
}
