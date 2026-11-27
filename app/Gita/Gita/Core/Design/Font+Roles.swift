//
//  Font+Roles.swift
//  Gita
//

import SwiftUI

/// Fonts are named by **role**, never by face or by a bare point size.
///
/// Two rules hold throughout:
///
/// 1. Every role is built with `relativeTo:` so Dynamic Type — and the in-app
///    text-size setting, which rides on it — scales the whole page in
///    proportion. `.system(size:)` and bare `.custom(_:size:)` opt out entirely.
/// 2. A role is the **same point size in both scripts**. The shloka is 27pt
///    whether it is Devanagari or IAST, a gloss is 16pt either way. Only the
///    face changes with the script, never the size.
extension Font {
    // Both faces are **bundled**, not system, and registered at launch by
    // `Fonts.register()`. Neither Inter nor Noto Sans Devanagari ships with
    // iOS or macOS, so a process that has not registered them draws in the
    // system face instead — silently, which is why registration happens before
    // the first view rather than lazily.
    //
    // Named by family, with the weight applied as a `.weight()` below. These
    // are variable fonts, whose named instances arrive with PostScript names
    // like `Inter-Regular_SemiBold`; asking for the family and a weight lets
    // CoreText pick the instance and keeps the roles legible.
    fileprivate static let devanagari = Fonts.devanagari
    fileprivate static let latin = Fonts.latin

    // The weights the reading surface uses, as roles rather than numbers.
    //
    // They were a step lighter — Noto Light for Devanagari, Inter Light for the
    // IAST shloka, Inter Regular for prose — and on a phone, on Sepia, at arm's
    // length, both scripts read as thin grey hairlines rather than as text.
    // Light was chosen to match the two faces' *colour* to each other; it did
    // that, but at a level too faint to read comfortably. The pairing below
    // keeps the two scripts at one colour and moves both up a step:
    //
    // - Devanagari Regular against Inter Regular for the shloka. Noto's matras
    //   still put more ink on the line than Inter does at the same weight, so
    //   the IAST is not taken heavier than this.
    // - Prose and glosses at Regular in Devanagari and Medium in Latin: at
    //   16–17pt Inter Regular is the thinner of the two by eye.
    // - Emphasis (word-by-word words, references, captions) at SemiBold, one
    //   step above the text it labels, so it still stands apart.
    fileprivate static let devanagariBody: Font.Weight = .regular
    fileprivate static let devanagariEmphasis: Font.Weight = .semibold
    fileprivate static let latinDisplay: Font.Weight = .regular
    fileprivate static let latinBody: Font.Weight = .medium
    fileprivate static let latinEmphasis: Font.Weight = .semibold

    // One size per role, shared by both scripts.
    private static let shlokaSize: CGFloat = 27
    private static let wordSize: CGFloat = 17
    private static let glossSize: CGFloat = 16
    private static let proseSize: CGFloat = 17

    /// The mula shloka — the largest, quietest thing on screen.
    static var shloka: Font {
        .custom(devanagari, size: shlokaSize, relativeTo: .title2)
            .weight(devanagariBody)
    }

    /// The same shloka in IAST, at the same size — and now at the same
    /// *colour*, which is the half of "same" that was missing.
    static var shlokaLatin: Font {
        .custom(latin, size: shlokaSize, relativeTo: .title2)
            .weight(latinDisplay)
    }

    /// The shloka at a stepped-down size, for a verse whose longest word does
    /// not fit the page at full size. See `VerseFit`.
    static func shloka(size: CGFloat, devanagari isDevanagari: Bool) -> Font {
        isDevanagari
            ? .custom(devanagari, size: size, relativeTo: .title2).weight(devanagariBody)
            : .custom(latin, size: size, relativeTo: .title2).weight(latinDisplay)
    }

    /// Chapter and verse reference, e.g. "2.47".
    static var verseReference: Font {
        .custom(devanagari, size: 15, relativeTo: .subheadline)
            .weight(devanagariEmphasis)
    }

    /// A single word in the word-by-word list, and its gloss beside it.
    static var wordDevanagari: Font {
        .custom(devanagari, size: wordSize, relativeTo: .body)
            .weight(devanagariEmphasis)
    }

    static var wordLatin: Font {
        .custom(latin, size: wordSize, relativeTo: .body).weight(latinEmphasis)
    }

    static var glossDevanagari: Font {
        .custom(devanagari, size: glossSize, relativeTo: .body)
            .weight(devanagariBody)
    }

    static var glossLatin: Font {
        .custom(latin, size: glossSize, relativeTo: .body).weight(latinBody)
    }

    /// Prose — translations and explanations.
    static var proseDevanagari: Font {
        .custom(devanagari, size: proseSize, relativeTo: .body)
            .weight(devanagariBody)
    }

    static var proseLatin: Font {
        .custom(latin, size: proseSize, relativeTo: .body).weight(latinBody)
    }

    /// Tracked labels and captions.
    ///
    /// This was the one role that named no face at all — `.system(design: .serif)`,
    /// which resolved to New York beside Georgia. With the Latin side set in
    /// Inter it has to be Inter too, or every caption in the app is in a
    /// different family from the sentence above it.
    static var label: Font {
        .custom(latin, size: 12, relativeTo: .caption).weight(latinEmphasis)
    }

    /// The Devanagari counterpart to `.label`, and the reason it exists.
    ///
    /// Captions used to be written `isDevanagari ? .glossDevanagari : .label` —
    /// a 16pt body-scaled face against a 12pt caption-scaled one. The two look
    /// close enough at Large and come apart badly above it, because `.body` and
    /// `.caption` grow at different rates: switching language on a panel at an
    /// accessibility text size relaid the whole thing.
    ///
    /// 13pt against the label's 12: Devanagari carries matras above and below
    /// the line, so at an equal point size it reads a shade small beside a
    /// Latin serif.
    static var labelDevanagari: Font {
        .custom(devanagari, size: 13, relativeTo: .caption)
            .weight(devanagariEmphasis)
    }

    /// A face at an explicit size, for the share card — which is rendered at
    /// fixed pixel dimensions and so cannot ride on Dynamic Type like the
    /// reading roles above. It still picks its face here rather than naming
    /// one, so the card cannot drift from the app's typography.
    static func card(devanagari: Bool, size: CGFloat, medium: Bool = false) -> Font {
        let face = devanagari ? Self.devanagari : latin
        let weight: Font.Weight = medium
            ? (devanagari ? devanagariEmphasis : latinEmphasis)
            : (devanagari ? devanagariBody : latinBody)
        return .custom(face, fixedSize: size).weight(weight)
    }
}
