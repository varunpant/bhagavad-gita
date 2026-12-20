//
//  SystemControlsTests.swift
//  GitaTests
//

import Testing
@testable import Gita

/// Where the rail gives way to the system's own column of controls. Only the
/// iPhone Duo's front screen: a vertical bar with no crease under the window.
struct SystemControlsTests {
    @Test(arguments: [
        // Every ordinary iPhone, the iPad and the Mac: no vertical bar.
        ("iPhone, any way up", false, false, false),
        // The open Duo held upright keeps horizontal bars.
        ("Duo open, upright", false, true, false),
        // The open Duo on its side puts the bars down the side, but the rail
        // stays: it lies over the left page, beside the crease.
        ("Duo open, on its side", true, true, false),
        ("Duo closed", true, false, true),
    ])
    func appliesOnlyOnTheFrontScreen(
        screen: String, hasVerticalBar: Bool, hasFold: Bool, expected: Bool
    ) {
        #expect(SystemControls.applies(hasVerticalBar: hasVerticalBar, hasFold: hasFold) == expected,
                "\(screen)")
    }
}
