//
//  ReaderLayout.swift
//  Gita
//

import CoreGraphics

/// How a verse page is arranged, decided from the space it has — never from
/// the kind of device it is on.
///
/// The same rule `PanelColumns` follows, for the same reason: an iPad in Split
/// View is as narrow as a phone, a Mac window is any shape at all, and on the
/// iPhone Duo `UIScreen.main` keeps reporting the closed screen while the app
/// is on the open one. The only measurement that is true everywhere is the
/// reader's own size, so rotating, folding and resizing a window all reduce to
/// "the size changed" and land here.
///
/// Pure and `nonisolated` so the whole table can be tested without a view.
nonisolated enum ReaderLayout: Equatable, Sendable {
    /// One centred column: the shloka, then everything below it. A phone in
    /// portrait, the closed Duo, a narrow iPad split, any tall window.
    case single

    /// Two pages side by side, like an open book: the shloka on the leading
    /// page, its translation, meaning and word-by-word on the trailing one.
    /// Any window that is wider than it is tall and has room for two readable
    /// columns — a phone or iPad turned sideways, the open Duo, a wide Mac
    /// window.
    case twoPage

    /// The narrowest a page may be and still set a shloka line without
    /// breaking it mid-word at the default text size.
    static let minimumPageWidth: CGFloat = 290

    /// Margin either side of a page, and the gutter between two pages when
    /// there is no fold to lay them around.
    static let pageMargin: CGFloat = 20

    /// Picks the arrangement for a reader of `size`.
    ///
    /// Two pages only when the window is landscape *and* each page would be
    /// at least `minimumPageWidth` — an iPhone SE turned sideways (667pt) just
    /// clears it, a portrait iPad (wider than any phone, but taller still)
    /// does not get it, because a tall single column is the better read there.
    static func make(size: CGSize) -> ReaderLayout {
        guard size.width > size.height else { return .single }
        let twoPages = 2 * minimumPageWidth + 4 * pageMargin
        return size.width >= twoPages ? .twoPage : .single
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
