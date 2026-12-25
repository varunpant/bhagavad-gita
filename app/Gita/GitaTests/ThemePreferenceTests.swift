//
//  ThemePreferenceTests.swift
//  GitaTests
//

import SwiftUI
import Testing
@testable import Gita

/// Light and dark. System stuck on one appearance because the app pinned the
/// window to what it had just read, and from then on read its own pin.
@MainActor
struct ThemePreferenceTests {

    @Test(arguments: [(ColorScheme.light, Theme.light), (.dark, .dark)])
    func systemTakesTheDevicesAppearance(device: ColorScheme, theme: Theme) {
        #expect(ThemePreference.system.resolve(for: device) == theme)
    }

    @Test func systemPinsNothing() {
        #expect(ThemePreference.system.pinnedColorScheme == nil)
    }

    @Test(arguments: [
        (ThemePreference.light, Theme.light),
        (.sepia, .sepia),
        (.vedapuran, .vedapuran),
        (.dark, .dark),
    ])
    func chosenThemeIgnoresTheDevice(preference: ThemePreference, theme: Theme) {
        #expect(preference.resolve(for: .light) == theme)
        #expect(preference.resolve(for: .dark) == theme)
        #expect(preference.pinnedColorScheme == theme.colorScheme)
    }

    @Test func sanctuaryExclusiveToVedapuran() {
        #expect(Theme.vedapuran.hasShlokaSanctuary)
        #expect(!Theme.light.hasShlokaSanctuary)
        #expect(!Theme.sepia.hasShlokaSanctuary)
        #expect(!Theme.dark.hasShlokaSanctuary)
    }
}
