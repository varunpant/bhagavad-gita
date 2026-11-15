//
//  ReaderLayoutTests.swift
//  GitaTests
//

import CoreGraphics
import Testing
@testable import Gita

/// The reader's arrangement is a function of its size alone, so every screen
/// the app runs on is a row in a table here — no simulator needed.
///
/// Sizes are the band a page fills (points), roughly what each device leaves
/// after its safe areas and the reader's header and footer.
struct ReaderLayoutTests {
    @Test(arguments: [
        // Phones, portrait.
        ("iPhone SE portrait", CGSize(width: 375, height: 520)),
        ("iPhone 18 Pro portrait", CGSize(width: 402, height: 700)),
        ("iPhone 18 Pro Max portrait", CGSize(width: 440, height: 770)),
        // The closed Duo is a narrow phone: the app as it has always been.
        ("Duo closed", CGSize(width: 382, height: 520)),
        // Tall windows get one column, however wide they are.
        ("Duo open, held in portrait", CGSize(width: 669, height: 800)),
        ("iPad 11-inch portrait", CGSize(width: 834, height: 1060)),
        ("iPad 13-inch portrait", CGSize(width: 1032, height: 1230)),
        ("iPad Split View third", CGSize(width: 320, height: 1230)),
        // Landscape, but too narrow for two readable pages.
        ("small Mac window", CGSize(width: 620, height: 500)),
    ])
    func singleColumn(_ name: String, _ size: CGSize) {
        #expect(ReaderLayout.make(size: size) == .single, "\(name)")
    }

    @Test(arguments: [
        ("iPhone SE landscape", CGSize(width: 667, height: 300)),
        ("iPhone 18 Pro landscape", CGSize(width: 756, height: 330)),
        ("iPhone 18 Pro Max landscape", CGSize(width: 830, height: 360)),
        ("Duo open", CGSize(width: 951, height: 560)),
        ("iPad 11-inch landscape", CGSize(width: 1210, height: 690)),
        ("iPad 13-inch landscape", CGSize(width: 1376, height: 890)),
        ("Mac window", CGSize(width: 1100, height: 700)),
    ])
    func twoPages(_ name: String, _ size: CGSize) {
        #expect(ReaderLayout.make(size: size) == .twoPage, "\(name)")
    }

    /// The threshold itself: two minimum pages plus their margins.
    @Test func threshold() {
        let edge = 2 * ReaderLayout.minimumPageWidth + 4 * ReaderLayout.pageMargin
        #expect(ReaderLayout.make(size: CGSize(width: edge, height: 300)) == .twoPage)
        #expect(ReaderLayout.make(size: CGSize(width: edge - 1, height: 300)) == .single)
        // Square is not landscape.
        #expect(ReaderLayout.make(size: CGSize(width: 900, height: 900)) == .single)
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
