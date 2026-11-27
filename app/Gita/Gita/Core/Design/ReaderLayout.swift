//
//  ReaderLayout.swift
//  Gita
//

import CoreGraphics

/// Whether the reader shows one page or two, decided in one place so the page,
/// the footer's switch and the drawer can never disagree about it — and so the
/// whole rule can be tested without a screen.
///
/// Two pages are a phone thing. They are offered:
///
/// - on an open iPhone Duo held like a book, whose crease runs top to bottom —
///   and there they are the default, because the crease is already a gutter;
/// - on any other phone turned on its side, where they are the reader's choice
///   and start off.
///
/// Never upright, never on iPad or the Mac (a tall, centred column is the
/// better read on a large screen), and never at an accessibility text size,
/// where each page would hold a word or two a line. The open Duo held upright
/// has its crease running *across*, which `PageGeometry` does not report as a
/// fold, so it reads as one page that scrolls as a whole.
///
/// The decision comes from measurements and the idiom, never from the device
/// model: on the Duo `UIScreen.main` keeps reporting the closed screen while
/// the app is on the open one.
nonisolated enum ReaderLayout: Equatable, Sendable {
    /// One centred column: the shloka, then everything below it.
    case single

    /// Two pages side by side, like an open book. See `ShlokaPage.spread` for
    /// what goes on each.
    case twoPage

    /// The narrowest a page may be and still set a shloka line without
    /// breaking it mid-word at the default text size.
    static let minimumPageWidth: CGFloat = 290

    /// Margin either side of a page, and the gutter between two pages when
    /// there is no fold to lay them around.
    static let pageMargin: CGFloat = 20

    /// Whether two pages are possible here at all — which is also whether the
    /// footer offers the switch.
    ///
    /// - Parameters:
    ///   - size: the pager's size.
    ///   - hasFold: an open Duo's crease runs top to bottom through the pager.
    ///   - isPhone: an iPhone, the Duo included, rather than an iPad or a Mac.
    ///   - isAccessibilitySize: the reading text is at an accessibility size.
    static func offersTwoPages(
        size: CGSize,
        hasFold: Bool,
        isPhone: Bool,
        isAccessibilitySize: Bool
    ) -> Bool {
        guard !isAccessibilitySize else { return false }
        if hasFold { return true }
        guard isPhone, size.width > size.height else { return false }
        return size.width >= 2 * minimumPageWidth + 4 * pageMargin
    }

    /// The arrangement for a reader of `size`.
    ///
    /// `preference` is the reader's own choice; nil means they have not made
    /// one, and the device's default stands — two pages across a crease, one
    /// on a phone on its side.
    static func make(
        size: CGSize,
        hasFold: Bool,
        isPhone: Bool,
        isAccessibilitySize: Bool,
        preference: Bool?
    ) -> ReaderLayout {
        guard offersTwoPages(size: size, hasFold: hasFold, isPhone: isPhone,
                             isAccessibilitySize: isAccessibilitySize)
        else { return .single }
        return (preference ?? hasFold) ? .twoPage : .single
    }

    /// Whether the reader's top bar should fold into its footer.
    ///
    /// A phone on its side has about 400pt of height, and a header and a
    /// footer between them took a third of it. Below this height the two rows
    /// become one.
    static func usesCompactChrome(height: CGFloat) -> Bool {
        height < 500
    }

    /// Where the two pages of a `.twoPage` spread go across `width`.
    ///
    /// With no fold, the pages are equal halves either side of a plain
    /// gutter. With one — the Duo's hinge, reported as a reserved region —
    /// the gutter is the fold itself plus a margin either side, so no line of
    /// text ever sits on the crease, and the pages take what is left on each
    /// side of it. The Duo's fold is close to, but not exactly at, the centre.
    ///
    /// - Parameter fold: the fold's horizontal extent in the reader's own
    ///   coordinates, or `nil` where there is none.
    static func spread(width: CGFloat, fold: ClosedRange<CGFloat>?) -> Spread {
        guard let fold, fold.lowerBound > 0, fold.upperBound < width else {
            let page = max(0, (width - 2 * pageMargin) / 2)
            return Spread(leading: page, gutter: 2 * pageMargin, trailing: page)
        }
        // The pages run from each outer edge to the fold, so the gutter is the
        // fold's own width plus a margin on each side of it.
        let leading = max(0, fold.lowerBound - pageMargin)
        let trailing = max(0, width - fold.upperBound - pageMargin)
        return Spread(
            leading: leading,
            gutter: width - leading - trailing,
            trailing: trailing
        )
    }

    struct Spread: Equatable, Sendable {
        let leading: CGFloat
        let gutter: CGFloat
        let trailing: CGFloat
    }
}
