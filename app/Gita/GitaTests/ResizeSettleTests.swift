//
//  ResizeSettleTests.swift
//  GitaTests
//

import Testing
@testable import Gita

/// The rule `ReaderView`'s resize task follows — see `ResizeSettle`.
struct ResizeSettleTests {
    /// A rotation with nothing else going on: the offset drifted the binding
    /// to a neighbour, and the reader goes back to the verse it was on.
    @Test func aDriftDuringTheWaitIsUndone() {
        #expect(ResizeSettle.verse(before: 93, jumpsBefore: 4, jumpsNow: 4, current: 92) == 93)
    }

    /// A link (or a bookmark, or the contents) during the wait wins: this is
    /// the cold launch from a `gita://` link that used to show the old page.
    @Test func aJumpDuringTheWaitWins() {
        #expect(ResizeSettle.verse(before: 1, jumpsBefore: 0, jumpsNow: 1, current: 93) == 93)
    }

    /// Several jumps count the same as one: the latest verse wins.
    @Test func theLatestOfSeveralJumpsWins() {
        #expect(ResizeSettle.verse(before: 1, jumpsBefore: 0, jumpsNow: 3, current: 700) == 700)
    }

    /// Nothing to settle on — the reader has no verse yet — stays nothing.
    @Test func noVerseAfterAJumpMeansNoScroll() {
        #expect(ResizeSettle.verse(before: 1, jumpsBefore: 0, jumpsNow: 1, current: nil) == nil)
    }

    /// No jump and no drift: the same verse, whichever way it is read.
    @Test func aStillReaderStaysPut() {
        #expect(ResizeSettle.verse(before: 50, jumpsBefore: 2, jumpsNow: 2, current: 50) == 50)
    }
}
