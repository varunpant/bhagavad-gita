//
//  DeepLinkUITests.swift
//  GitaUITests
//

import XCTest

/// Going to a far verse in one move — a `gita://` link, a bookmark — must land
/// the *page* there, not just the reader's idea of where it is.
///
/// Both bugs these pin down had the same symptom: the header and the footer
/// said 2.47 while the page still showed the verse before. So every check here
/// reads the shloka on screen (`shownPage`), the same way `RotationUITests`
/// does, and never the reference alone.
@MainActor
final class DeepLinkUITests: XCTestCase {

    private static let link = URL(string: "gita://verse/2/47")!

    override func setUp() async throws {
        continueAfterFailure = false
        #if os(iOS)
        XCUIDevice.shared.orientation = .portrait
        #endif
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // A fresh start opens at 1.1: far enough from 2.47 that its page has
        // never been laid out, which is what makes the jump a jump.
        app.launchArguments += ["-resetSettings", "-skipSplash", "-startInEnglish"] + extra
        #if os(macOS)
        // Or macOS restores the windows an earlier test left, and "one
        // window" means nothing.
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        #endif
        app.launch()
        return app
    }

    /// The label of the shloka actually on screen, "Chapter 2, verse 47".
    private func shownPage(_ app: XCUIApplication) -> String? {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Chapter ' AND label CONTAINS ', verse '"))
            .allElementsBoundByIndex
            .first { $0.isHittable }?
            .label
    }

    /// Waits for the reference to name the verse, then — after a pause long
    /// enough for anything that would scroll the pager back to have done so —
    /// checks the page is that verse too.
    private func expectOn(_ chapter: Int, _ verse: Int, in app: XCUIApplication,
                          _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let reference = app.staticTexts["verseReference"]
        let moved = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "\(chapter).\(verse)"), object: reference)
        XCTAssertEqual(XCTWaiter().wait(for: [moved], timeout: 15), .completed,
                       "\(context): the reader never went to \(chapter).\(verse)",
                       file: file, line: line)
        // The resize race undid a link 350ms after the width settled.
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(reference.label.contains("\(chapter).\(verse)"), true,
                       "\(context): the reader went back, to \(reference.label)", file: file, line: line)
        let page = shownPage(app) ?? "nothing"
        XCTAssertTrue(page.hasPrefix("Chapter \(chapter), verse \(verse)"),
                      "\(context): the reference says \(chapter).\(verse) but the page shows \(page)",
                      file: file, line: line)
    }

    // MARK: - Links

    /// A link arriving with the app already open and settled. On iOS,
    /// XCUITest delivers a link by launching the app again, so there this is a
    /// second cold launch; on the Mac it is the running window.
    func testALinkMovesThePage() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 1)
        app.open(Self.link)
        expectOn(2, 47, in: app, "link into a running app")
    }

    /// A link arriving as the app starts — the widget's and the shared link's
    /// usual case. The first layout changes the pager's width, and the resize
    /// task used to scroll back to the verse it read before its 350ms wait,
    /// undoing the link. Racy by nature, so it is tried three times: before
    /// the fix three launches in four lost the link.
    func testALinkAtLaunchIsNotUndoneByTheFirstLayout() {
        for attempt in 1 ... 3 {
            let app = launch()
            app.open(Self.link)
            expectOn(2, 47, in: app, "link at launch, attempt \(attempt)")
            app.terminate()
        }
    }

    #if os(macOS)
    /// On the Mac a link used to open a second window, every time.
    func testALinkUsesTheWindowAlreadyOpen() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.windows.count, 1)
        for _ in 0 ..< 2 {
            app.open(Self.link)
            expectOn(2, 47, in: app, "link on the Mac")
        }
        XCTAssertEqual(app.windows.count, 1, "a link opened another window")
    }
    #endif

    // MARK: - Bookmarks

    /// A kept verse, chosen from the panel while the reader is far from it:
    /// the panel closes and the page — not just the reference — is the verse.
    ///
    /// 2.40 rather than 2.47, with progress seeded: reaching 2.47 earns a goal,
    /// and its toast lies over the header's bookmark button for four seconds,
    /// so the tap that should keep the verse landed on the toast.
    func testABookmarkOpensItsVerse() {
        let app = launch(["-seedProgress"])
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 15))
        app.open(URL(string: "gita://verse/2/40")!)
        expectOn(2, 40, in: app, "before keeping it")
        app.buttons["bookmarkButton"].tap()
        XCTAssertEqual(app.buttons["bookmarkButton"].label, "Remove bookmark", "2.40 was not kept")

        // Far away, so the kept verse's page is no longer laid out — through
        // the contents, not a link: on iOS XCUITest opens a link by launching
        // the app again, and `-resetSettings` then wipes the bookmark.
        app.buttons["menuButton"].tap()
        XCTAssertTrue(app.buttons["Contents"].waitForExistence(timeout: 5))
        app.buttons["Contents"].tap()
        let chapter = app.buttons["chapter-18"]
        for _ in 0 ..< 10 where !chapter.isHittable { app.swipeUp() }
        chapter.tap()
        let far = app.buttons["Verse 18.66"]
        for _ in 0 ..< 14 where !far.isHittable { app.swipeUp() }
        far.tap()
        expectOn(18, 66, in: app, "moving away")

        app.buttons["menuButton"].tap()
        XCTAssertTrue(app.buttons["Bookmarks"].waitForExistence(timeout: 5))
        app.buttons["Bookmarks"].tap()
        let kept = app.buttons["bookmark-2.40"]
        XCTAssertTrue(kept.waitForExistence(timeout: 5), "2.40 is not in the bookmarks")
        kept.tap()

        XCTAssertTrue(kept.waitForNonExistence(timeout: 5), "the bookmarks panel stayed open")
        expectOn(2, 40, in: app, "bookmark chosen")
    }
}
