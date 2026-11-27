//
//  ReaderLayoutTests.swift
//  GitaTests
//

import CoreGraphics
import Testing
@testable import Gita

/// One page or two is a function of the pager's size, the fold, the idiom,
/// the text size and the reader's choice — so every screen the app runs on is
/// a row in a table here, no simulator needed.
///
/// Sizes are the band a page fills (points), roughly what each device leaves
/// after its safe areas and the reader's header and footer.
struct ReaderLayoutTests {
    private func layout(
        _ size: CGSize, fold: Bool = false, phone: Bool = true,
        accessibility: Bool = false, preference: Bool? = nil
    ) -> ReaderLayout {
        ReaderLayout.make(size: size, hasFold: fold, isPhone: phone,
                          isAccessibilitySize: accessibility, preference: preference)
    }

    private func offered(
        _ size: CGSize, fold: Bool = false, phone: Bool = true, accessibility: Bool = false
    ) -> Bool {
        ReaderLayout.offersTwoPages(size: size, hasFold: fold, isPhone: phone,
                                    isAccessibilitySize: accessibility)
    }

    /// Upright phones, including the closed Duo, never offer two pages.
    @Test(arguments: [
        ("iPhone SE portrait", CGSize(width: 375, height: 520)),
        ("iPhone 18 Pro portrait", CGSize(width: 402, height: 700)),
        ("Duo closed", CGSize(width: 382, height: 520)),
        // The open Duo upright: its crease runs across, which is not a fold
        // that splits a page, so it reads as one tall page.
        ("Duo open, upright", CGSize(width: 669, height: 800)),
    ])
    func uprightIsOnePage(_ name: String, _ size: CGSize) {
        #expect(!offered(size), "\(name)")
        #expect(layout(size, preference: true) == .single, "\(name)")
    }

    /// A phone on its side offers two pages and starts on one.
    @Test(arguments: [
        ("iPhone SE landscape", CGSize(width: 667, height: 300)),
        ("iPhone 18 Pro landscape", CGSize(width: 756, height: 330)),
        ("iPhone 18 Pro Max landscape", CGSize(width: 830, height: 360)),
        ("Duo closed, on its side", CGSize(width: 678, height: 380)),
    ])
    func phoneOnItsSideOffersAndStartsSingle(_ name: String, _ size: CGSize) {
        #expect(offered(size), "\(name)")
        #expect(layout(size) == .single, "\(name)")
        #expect(layout(size, preference: true) == .twoPage, "\(name)")
    }

    /// The open Duo held like a book starts on two pages, and can be put back.
    @Test func openDuoDefaultsToTwoPages() {
        let size = CGSize(width: 951, height: 560)
        #expect(offered(size, fold: true))
        #expect(layout(size, fold: true) == .twoPage)
        #expect(layout(size, fold: true, preference: false) == .single)
    }

    /// iPad and Mac read one centred column, however wide — and the switch is
    /// not offered, because it would do nothing.
    @Test(arguments: [
        ("iPad 11-inch landscape", CGSize(width: 1210, height: 690)),
        ("iPad 13-inch landscape", CGSize(width: 1376, height: 890)),
        ("iPad 13-inch portrait", CGSize(width: 1032, height: 1230)),
        ("Mac window", CGSize(width: 1100, height: 700)),
    ])
    func largeScreensAreOnePage(_ name: String, _ size: CGSize) {
        #expect(!offered(size, phone: false), "\(name)")
        #expect(layout(size, phone: false, preference: true) == .single, "\(name)")
    }

    /// At an accessibility text size a page would hold a word or two a line.
    @Test func accessibilitySizesAreOnePage() {
        #expect(!offered(CGSize(width: 951, height: 560), fold: true, accessibility: true))
        #expect(layout(CGSize(width: 830, height: 360), accessibility: true, preference: true) == .single)
    }

    /// The threshold for a phone with no fold: two minimum pages and margins.
    @Test func threshold() {
        let edge = 2 * ReaderLayout.minimumPageWidth + 4 * ReaderLayout.pageMargin
        #expect(offered(CGSize(width: edge, height: 300)))
        #expect(!offered(CGSize(width: edge - 1, height: 300)))
        // Square is not on its side.
        #expect(!offered(CGSize(width: 900, height: 900)))
    }

    @Test func compactChromeOnlyWhenShort() {
        #expect(ReaderLayout.usesCompactChrome(height: 402))     // phone on its side
        #expect(ReaderLayout.usesCompactChrome(height: 466))     // closed Duo on its side
        #expect(!ReaderLayout.usesCompactChrome(height: 669))    // open Duo
        #expect(!ReaderLayout.usesCompactChrome(height: 874))    // phone upright
    }

    // MARK: - Spread

    @Test func spreadWithoutFoldIsTwoEqualHalves() {
        let spread = ReaderLayout.spread(width: 1000, fold: nil)
        #expect(spread.leading == spread.trailing)
        #expect(spread.leading + spread.gutter + spread.trailing == 1000)
    }

    /// The Duo's fold is not quite central — 455.5 to 495.5 on a 951pt screen —
    /// and the pages must end before it on both sides, not be equal halves.
    @Test func spreadKeepsTextOffTheFold() {
        let fold: ClosedRange<CGFloat> = 455.5 ... 495.5
        let spread = ReaderLayout.spread(width: 951, fold: fold)

        #expect(spread.leading <= fold.lowerBound - ReaderLayout.pageMargin)
        #expect(951 - spread.trailing >= fold.upperBound + ReaderLayout.pageMargin)
        #expect(abs(spread.leading + spread.gutter + spread.trailing - 951) < 0.001)
    }

    /// A region that does not lie inside the page — a stale value from before a
    /// rotation, say — is ignored rather than producing a negative page.
    @Test func spreadIgnoresAFoldOutsideThePage() {
        #expect(ReaderLayout.spread(width: 700, fold: 800 ... 840)
                == ReaderLayout.spread(width: 700, fold: nil))
    }
}
