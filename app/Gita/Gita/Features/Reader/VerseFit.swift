//
//  VerseFit.swift
//  Gita
//

import CoreText
import Foundation

/// The size a shloka is set at on a page of a given width, and the lines to set.
///
/// Sandhi joins Sanskrit words into compounds, and a word cannot wrap. In IAST
/// especially — "kārpaṇya-doṣopahata-svabhāvaḥ" is one word — the longest are
/// wider than a page at the full 27pt, and the text system then breaks them
/// mid-word with no mark: one word read as two. So the shloka steps down,
/// 27 → 24 → 21pt, until its longest word fits. A word still too wide at 21pt
/// gets soft hyphens between its letters, so where it does break, the break
/// shows a hyphen. Only that verse changes size.
///
/// Measured with CoreText in the app's own face and weight, which is the same
/// measurement the text system makes. Point sizes are scaled by the reading
/// text size before measuring. The same rule as RigVeda's, over lines rather
/// than one block, because a Gita shloka is composed in lines.
nonisolated struct VerseFit: Equatable, Sendable {

    static let steps: [CGFloat] = [27, 24, 21]

    /// Unscaled point size to pass to the shloka font.
    let size: CGFloat
    /// The lines, with soft hyphens in any word that still does not fit.
    let lines: [String]

    init(lines: [String], devanagari: Bool, measure: CGFloat, scale: CGFloat = 1) {
        let face = devanagari ? Fonts.devanagari : Fonts.latin
        let words = lines.flatMap { $0.split(whereSeparator: \.isWhitespace) }
        let full = Self.steps[0]
        guard measure > 0, let longest = words.max(by: {
            Self.width(of: $0, face: face, size: full) < Self.width(of: $1, face: face, size: full)
        }) else {
            self.size = full
            self.lines = lines
            return
        }

        let fitting = Self.steps.first {
            Self.width(of: longest, face: face, size: $0 * scale) <= measure
        }
        self.size = fitting ?? Self.steps[Self.steps.count - 1]
        guard fitting == nil else { self.lines = lines; return }

        // Still too wide at the smallest step: soft hyphens between letters. A
        // Swift `Character` is a whole grapheme cluster, so a vowel sign or a
        // virama never separates from its consonant.
        let pointSize = size * scale
        self.lines = lines.map { line in
            line.split(separator: " ", omittingEmptySubsequences: false).map { word in
                Self.width(of: word, face: face, size: pointSize) > measure
                    ? word.map(String.init).joined(separator: "\u{00AD}")
                    : String(word)
            }
            .joined(separator: " ")
        }
    }

    /// Whether any word had to be hyphenated.
    var isHyphenated: Bool { lines.contains { $0.contains("\u{00AD}") } }

    /// A word's width in the shloka's face at `size`, Regular weight — the
    /// weight `Font.shloka` and `Font.shlokaLatin` both draw at.
    ///
    /// By family and weight rather than by name: both faces are variable, and
    /// `CTFontCreateWithName` given a family name can quietly fall back to
    /// another face, which would measure the wrong glyphs.
    static func width(of word: some StringProtocol, face: String, size: CGFloat) -> CGFloat {
        let descriptor = CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: face,
            kCTFontTraitsAttribute: [kCTFontWeightTrait: 0.0],
        ] as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
        let string = NSAttributedString(
            string: String(word),
            attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        )
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(string), nil, nil, nil))
    }
}
