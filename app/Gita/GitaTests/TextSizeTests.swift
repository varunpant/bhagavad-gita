//
//  TextSizeTests.swift
//  GitaTests
//

import SwiftUI
import Testing
@testable import Gita

/// The four reading sizes, the ladders they replaced, and the pinch
/// arithmetic that moves between them.
struct TextSizeTests {

    @Test func fourSizesNumberedOneToFour() {
        #expect(TextSize.allCases == [.normal, .large, .larger, .largest])
        #expect(TextSize.allCases.map(\.number) == [1, 2, 3, 4])
    }

    /// At the system default, the sizes step up one Dynamic Type size each.
    @Test func stepsOverTheSystemDefault() {
        #expect(TextSize.normal.dynamicTypeSize(over: .large) == .large)
        #expect(TextSize.large.dynamicTypeSize(over: .large) == .xLarge)
        #expect(TextSize.larger.dynamicTypeSize(over: .large) == .xxLarge)
        #expect(TextSize.largest.dynamicTypeSize(over: .large) == .xxxLarge)
    }

    /// A reader who set larger text in iOS keeps it, and steps up from there,
    /// capped at the largest size there is.
    @Test func stepsOverTheReadersOwnSize() {
        #expect(TextSize.normal.dynamicTypeSize(over: .xxLarge) == .xxLarge)
        #expect(TextSize.largest.dynamicTypeSize(over: .xxLarge) == .accessibility2)
        #expect(TextSize.largest.dynamicTypeSize(over: .accessibility4) == .accessibility5)
    }

    /// Anyone on the old Large or Extra Large keeps the size they read at;
    /// the two at or below the default become Normal.
    @Test func storedValuesFromEveryOlderLadder() {
        #expect(TextSize(stored: "small") == .normal)
        #expect(TextSize(stored: "medium") == .normal)
        #expect(TextSize(stored: "large") == .large)
        #expect(TextSize(stored: "extraLarge") == .largest)
        #expect(TextSize(stored: "larger") == .larger)
        #expect(TextSize(stored: "huge") == nil)
    }

    @Test func steppingStopsAtTheEnds() {
        #expect(TextSize.normal.stepped(by: -1) == nil)
        #expect(TextSize.largest.stepped(by: 1) == nil)
        #expect(TextSize.normal.stepped(by: 1) == .large)
    }

    // MARK: - Pinch

    /// A small pinch stays where it started; a clear one moves one size; a
    /// wide one goes as far as the ends and no further.
    @Test func pinchLandsOnTheNearestSize() {
        #expect(TextZoom.level(from: .normal, scale: 1.03, system: .large) == .normal)
        #expect(TextZoom.level(from: .normal, scale: 1.12, system: .large) == .large)
        #expect(TextZoom.level(from: .normal, scale: 1.24, system: .large) == .larger)
        #expect(TextZoom.level(from: .normal, scale: 1.4, system: .large) == .largest)
        #expect(TextZoom.level(from: .normal, scale: 3, system: .large) == .largest)
        #expect(TextZoom.level(from: .largest, scale: 0.5, system: .large) == .normal)
        #expect(TextZoom.level(from: .large, scale: 0.97, system: .large) == .large)
    }

    /// Mid-pinch the page follows the fingers inside the range and stiffens
    /// past either end, so the limit is felt rather than met as a wall.
    @Test func previewStiffensPastTheEnds() {
        let range = TextZoom.range(from: .normal, system: .large)
        #expect(range.lowerBound == 1)
        #expect(TextZoom.preview(from: .normal, scale: 1.1, system: .large) == 1.1)
        let pastTop = TextZoom.preview(from: .normal, scale: range.upperBound * 1.5, system: .large)
        #expect(pastTop > range.upperBound)
        #expect(pastTop < range.upperBound * 1.5)
        #expect(TextZoom.isPastEnd(from: .normal, scale: 0.85, system: .large))
        #expect(!TextZoom.isPastEnd(from: .normal, scale: 0.97, system: .large))
    }

    @Test func fitScaleIsOneAtTheDefault() {
        #expect(TextZoom.scale(.normal, system: .large) == 1)
        #expect(TextZoom.scale(.largest, system: .large) > 1.3)
    }
}
