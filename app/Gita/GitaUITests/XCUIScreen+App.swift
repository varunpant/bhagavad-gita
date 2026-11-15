//
//  XCUIScreen+App.swift
//  GitaUITests
//

import XCTest

extension XCUIScreen {
    /// The screen the app is actually on.
    ///
    /// `XCUIScreen.main` is the device's primary display, and on an iPhone
    /// Duo that is the *outer* screen — dark while the phone is open and the
    /// app is on the inner one, so every capture of the open Duo came back
    /// black. With more than one screen, take the one whose size matches the
    /// app's window, either way up (a screen reports its size as the panel is
    /// mounted, not as it is turned).
    static func showing(_ app: XCUIApplication = XCUIApplication()) -> XCUIScreen {
        let screens = XCUIScreen.screens
        guard screens.count > 1 else { return .main }

        let window = app.windows.firstMatch.frame.size
        func matches(_ screen: XCUIScreen) -> Bool {
            let size = screen.screenshot().image.size
            let close = { (a: CGFloat, b: CGFloat) in abs(a - b) < 2 }
            return (close(size.width, window.width) && close(size.height, window.height))
                || (close(size.width, window.height) && close(size.height, window.width))
        }
        return screens.first(where: matches) ?? .main
    }
}
