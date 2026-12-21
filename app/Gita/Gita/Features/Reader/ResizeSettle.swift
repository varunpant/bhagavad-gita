//
//  ResizeSettle.swift
//  Gita
//

/// Which verse the pager is put back on once its width has changed.
///
/// A new width — a rotation, an unfold, a resized window, the first layout of
/// all — leaves the paging offset in the old points, part way into some other
/// verse, so the reader scrolls back to a verse 350ms later. Which one is the
/// whole question, and both obvious answers were wrong:
///
/// - **The verse after the wait.** The offset drifts while the pages resize,
///   and the binding can follow it to a neighbour; the reader then settled on
///   the drifted verse.
/// - **The verse before the wait, always.** A link landing inside the wait was
///   undone: the header showed the linked verse and the page the old one. On
///   the Mac that was three launches in four from a `gita://` link.
///
/// So: the verse from before the wait, unless the reader was sent somewhere on
/// purpose during it — a link, a bookmark, the contents — counted by `jumps`.
///
/// Pure and `nonisolated`, like `DeepLink`, so `ResizeSettleTests` can pin the
/// rule without a pager.
nonisolated enum ResizeSettle {
    static func verse(before: Int, jumpsBefore: Int, jumpsNow: Int, current: Int?) -> Int? {
        jumpsNow == jumpsBefore ? before : current
    }
}
