//
//  TextSizeTests.swift
//  GitaTests
//

import SwiftUI
import Testing
@testable import Gita

/// The three reading sizes, the four-size ladder they replaced, and the pinch
/// arithmetic that moves between them.
struct TextSizeTests {

    @Test func threeSizes() {
        #expect(TextSize.allCases == [.medium, .large, .extraLarge])
    }

    /// At the system default these are the sizes the app always drew.
    @Test func stepsOverTheSystemDefault() {
        #expect(TextSize.medium.dynamicTypeSize(over: .large) == .large)
        #expect(TextSize.large.dynamicTypeSize(over: .large) == .xLarge)
        #expect(TextSize.extraLarge.dynamicTypeSize(over: .large) == .xxxLarge)
    }

    /// A reader who set larger text in iOS keeps it, and steps up from there,
    /// capped at the largest size there is.
    @Test func stepsOverTheReadersOwnSize() {
        #expect(TextSize.medium.dynamicTypeSize(over: .xxLarge) == .xxLarge)
        #expect(TextSize.extraLarge.dynamicTypeSize(over: .xxLarge) == .accessibility2)
        #expect(TextSize.extraLarge.dynamicTypeSize(over: .accessibility4) == .accessibility5)
    }

    @Test func storedValuesIncludingTheOldSmall() {
        #expect(TextSize(stored: "small") == .medium)
        #expect(TextSize(stored: "medium") == .medium)
        #expect(TextSize(stored: "extraLarge") == .extraLarge)
        #expect(TextSize(stored: "huge") == nil)
    }

    @Test func steppingStopsAtTheEndsAndTheButtonWraps() {
        #expect(TextSize.medium.stepped(by: -1) == nil)
        #expect(TextSize.extraLarge.stepped(by: 1) == nil)
        #expect(TextSize.medium.stepped(by: 1) == .large)
        #expect(TextSize.extraLarge.next == .medium)
    }

    // MARK: - Pinch

    /// A small pinch stays where it started; a clear one moves one size; a
    /// wide one goes as far as the ends and no further.
    @Test func pinchLandsOnTheNearestSize() {
        #expect(TextZoom.level(from: .medium, scale: 1.03, system: .large) == .medium)
        #expect(TextZoom.level(from: .medium, scale: 1.12, system: .large) == .large)
        #expect(TextZoom.level(from: .medium, scale: 1.4, system: .large) == .extraLarge)
        #expect(TextZoom.level(from: .medium, scale: 3, system: .large) == .extraLarge)
        #expect(TextZoom.level(from: .extraLarge, scale: 0.5, system: .large) == .medium)
        #expect(TextZoom.level(from: .large, scale: 0.97, system: .large) == .large)
    }

    /// Mid-pinch the page follows the fingers inside the range and stiffens
    /// past either end, so the limit is felt rather than met as a wall.
    @Test func previewStiffensPastTheEnds() {
        let range = TextZoom.range(from: .medium, system: .large)
        #expect(range.lowerBound == 1)
        #expect(TextZoom.preview(from: .medium, scale: 1.1, system: .large) == 1.1)
        let pastTop = TextZoom.preview(from: .medium, scale: range.upperBound * 1.5, system: .large)
        #expect(pastTop > range.upperBound)
        #expect(pastTop < range.upperBound * 1.5)
        #expect(TextZoom.isPastEnd(from: .medium, scale: 0.85, system: .large))
        #expect(!TextZoom.isPastEnd(from: .medium, scale: 0.97, system: .large))
    }

    @Test func fitScaleIsOneAtTheDefault() {
        #expect(TextZoom.scale(.medium, system: .large) == 1)
        #expect(TextZoom.scale(.extraLarge, system: .large) > 1.3)
    }
}
