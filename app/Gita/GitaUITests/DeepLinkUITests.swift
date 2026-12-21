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
        app.launch()
        #if os(macOS)
        // Launched by XCUITest after the first test, the Mac app sometimes
        // comes up with no window at all (opened from the Finder or the Dock it
        // always has one). A link makes one — see `handlesExternalEvents` in
        // `GitaApp` — and 1.1 is where a fresh start opens anyway.
        if !app.staticTexts["verseReference"].waitForExistence(timeout: 5) {
            app.open(URL(string: "gita://verse/1/1")!)
        }
        #endif
        return app
    }

    /// The label of the shloka actually on screen, "Chapter 2, verse 47": the
    /// one whose centre lies inside the window. The pager keeps its neighbours
    /// laid out either side, off the window's edges. By frame rather than
    /// `isHittable`, which the Mac reports false for text.
    private func shownPage(_ app: XCUIApplication) -> String? {
        let window = app.windows.firstMatch.frame
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Chapter ' AND label CONTAINS ', verse '"))
            .allElementsBoundByIndex
            .first { window.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }?
            .label
    }

    /// A tap on iOS, a click on the Mac, where XCUITest's synthesised tap on
    /// these buttons was found to time out without pressing anything.
    private func press(_ element: XCUIElement) {
        #if os(macOS)
        // A row in a panel can be reported not hittable while it is plainly
        // on screen; its own frame is still the right place to click.
        if element.isHittable {
            element.click()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).click()
        }
        #else
        element.tap()
        #endif
    }

    /// Further down a list: a swipe on iOS, the scroll wheel on the Mac, which
    /// has no swipe.
    private func scrollDown(_ app: XCUIApplication) {
        #if os(macOS)
        app.windows.firstMatch.scroll(byDeltaX: 0, deltaY: -200)
        #else
        app.swipeUp()
        #endif
    }

    /// The footer's reference, "2.47". iOS puts a text's string in its label;
    /// the Mac puts it in its value and leaves the label empty.
    private func referenceText(_ app: XCUIApplication) -> String {
        let reference = app.staticTexts["verseReference"]
        return reference.label.isEmpty ? (reference.value as? String ?? "") : reference.label
    }

    /// Waits for the reference to name the verse, then — after a pause long
    /// enough for anything that would scroll the pager back to have done so —
    /// checks the page is that verse too.
    private func expectOn(_ chapter: Int, _ verse: Int, in app: XCUIApplication,
                          _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let reference = app.staticTexts["verseReference"]
        let moved = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@",
                                   "\(chapter).\(verse)", "\(chapter).\(verse)"), object: reference)
        XCTAssertEqual(XCTWaiter().wait(for: [moved], timeout: 15), .completed,
                       "\(context): the reader never went to \(chapter).\(verse)",
                       file: file, line: line)
        // The resize race undid a link 350ms after the width settled.
        Thread.sleep(forTimeInterval: 1.5)
        let now = referenceText(app)
        XCTAssertTrue(now.contains("\(chapter).\(verse)"),
                      "\(context): the reader went back, to \(now)", file: file, line: line)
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
    /// On the Mac a link used to open a second window, every time. Counted
    /// before and after rather than expected to be one: macOS may restore a
    /// window an earlier test left open.
    func testALinkUsesTheWindowAlreadyOpen() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["verseReference"].waitForExistence(timeout: 15))
        let before = app.windows.count
        for _ in 0 ..< 2 {
            app.open(Self.link)
            expectOn(2, 47, in: app, "link on the Mac")
        }
        XCTAssertEqual(app.windows.count, before, "a link opened another window")
    }
    #endif

    // MARK: - Bookmarks

    // iOS only. On the Mac, XCUITest would not keep the window in front after
    // a link, so no press reached it; the same journey was checked there by
    // hand, with real clicks, on 21 Dec 2026, and behaves the same.
    #if os(iOS)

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
        press(app.buttons["bookmarkButton"])
        let keptIt = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Remove bookmark'"),
                                               object: app.buttons["bookmarkButton"])
        XCTAssertEqual(XCTWaiter().wait(for: [keptIt], timeout: 5), .completed, "2.40 was not kept")

        // Far away, so the kept verse's page is no longer laid out — through
        // the contents, not a link: XCUITest opens a link on iOS by launching
        // the app again, and `-resetSettings` then wipes the bookmark.
        press(app.buttons["menuButton"])
        XCTAssertTrue(app.buttons["Contents"].waitForExistence(timeout: 5))
        press(app.buttons["Contents"])
        let chapter = app.buttons["chapter-18"]
        for _ in 0 ..< 10 where !chapter.isHittable { scrollDown(app) }
        press(chapter)
        let far = app.buttons["Verse 18.66"]
        for _ in 0 ..< 14 where !far.isHittable { scrollDown(app) }
        press(far)
        expectOn(18, 66, in: app, "moving away")

        press(app.buttons["menuButton"])
        XCTAssertTrue(app.buttons["Bookmarks"].waitForExistence(timeout: 5))
        press(app.buttons["Bookmarks"])
        let kept = app.buttons["bookmark-2.40"]
        XCTAssertTrue(kept.waitForExistence(timeout: 5), "2.40 is not in the bookmarks")
        press(kept)

        XCTAssertTrue(kept.waitForNonExistence(timeout: 5), "the bookmarks panel stayed open")
        expectOn(2, 40, in: app, "bookmark chosen")
    }
    #endif
}
