//
//  VerseFitTests.swift
//  GitaTests
//

import CoreText
import Foundation
import Testing
@testable import Gita

/// A shloka steps down until its longest word fits the page, and hyphenates a
/// word that still does not — so no word is ever broken without a mark.
@MainActor
struct VerseFitTests {
    init() { Fonts.register() }

    /// 2.7's IAST carries one of the longest compounds in the Gita.
    private let iast = ["kārpaṇyadoṣopahatasvabhāvaḥ pṛcchāmi tvāṃ dharmasammūḍhacetāḥ"]
    private let deva = ["कर्मण्येवाधिकारस्ते मा फलेषु कदाचन"]

    @Test func measuresInTheBundledFace() throws {
        let descriptor = CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: Fonts.latin,
        ] as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, 27, nil)
        #expect(CTFontCopyFamilyName(font) as String == Fonts.latin)
    }

    @Test func aShortVerseKeepsTheFullSize() {
        let fit = VerseFit(lines: deva, devanagari: true, measure: 400)
        #expect(fit.size == 27)
        #expect(fit.lines == deva)
    }

    /// Each smaller step is tried before hyphenating.
    @Test func stepsDownBeforeHyphenating() {
        let word = iast[0].split(separator: " ")[0]
        let at24 = VerseFit.width(of: word, face: Fonts.latin, size: 24)
        let fit = VerseFit(lines: iast, devanagari: false, measure: at24 + 1)
        #expect(fit.size == 24)
        #expect(!fit.isHyphenated)
    }

    @Test func hyphenatesOnlyWhatStillDoesNotFit() {
        let fit = VerseFit(lines: iast, devanagari: false, measure: 150)
        #expect(fit.size == 21)
        #expect(fit.isHyphenated)
        // Stripping the soft hyphens gives back the verse unchanged.
        #expect(fit.lines.map { $0.replacingOccurrences(of: "\u{00AD}", with: "") } == iast)
        // "pṛcchāmi" fits and is left alone.
        #expect(fit.lines[0].contains(" pṛcchāmi "))
    }

    /// A larger reading size measures larger, so it steps down sooner.
    @Test func scaleMeasuresAtTheReadingSize() {
        let word = iast[0].split(separator: " ")[0]
        let measure = VerseFit.width(of: word, face: Fonts.latin, size: 27) + 1
        #expect(VerseFit(lines: iast, devanagari: false, measure: measure).size == 27)
        #expect(VerseFit(lines: iast, devanagari: false, measure: measure, scale: 1.35).size < 27)
    }

    @Test func noMeasureLeavesTheVerseAlone() {
        let fit = VerseFit(lines: iast, devanagari: false, measure: 0)
        #expect(fit.size == 27)
        #expect(fit.lines == iast)
    }
}

