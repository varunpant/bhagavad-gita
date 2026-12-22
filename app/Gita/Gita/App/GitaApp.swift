//
//  GitaApp.swift
//  Gita
//

import SwiftUI

@main
struct GitaApp: App {
    /// Shared, injected rather than reached for through a singleton — this is
    /// what lets previews and tests run without the bundled database.
    /// Opened once and shared, rather than three times over in three
    /// initialisers.
    private static let store = UserDatabase.shared

    /// Both faces are bundled rather than system, so nothing can draw in them
    /// until they are registered. Done here, in `init`, because a `.task` on
    /// the root view runs *after* the first layout — long enough for the
    /// splash and the first verse to be composed in the system face and then
    /// reflowed once the real one arrives.
    init() {
        Fonts.register()
    }

    @State private var library = Library()
    @State private var settings = Settings(store: Self.store)
    @State private var semanticIndex = SemanticIndex()
    @State private var drawer = Drawer()
    @State private var bookmarks = Bookmarks(store: Self.store)
    @State private var progress = ReadingProgress(store: Self.store)
    /// What the reader has done towards marking the verse in front of them —
    /// written by `ReadingTrackerModifier`, drawn by the header's meter.
    @State private var dwell = ReadingDwell()

    var body: some Scene {
        WindowGroup {
            RootView()
                // A `gita://` link goes to the window already open. Without
                // this, on the Mac, SwiftUI opened a new window per link — a
                // shared verse added a window each time it was clicked, and the
                // new one was built on the saved verse and then left there,
                // because the link arrived before its pager had laid out.
                // iOS has one scene and ignores it.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .environment(library)
                .environment(settings)
                .environment(semanticIndex)
                .environment(drawer)
                .environment(bookmarks)
                .environment(progress)
                .environment(dwell)
                .modifier(ThemedModifier(preference: settings.theme))
        }
        #if os(macOS)
        // ⌘= and ⌘− step the reading size, as in every reader on the Mac —
        // the trackpad pinch does the same on the page.
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Larger Text") {
                    if let larger = settings.textSize.stepped(by: 1) { settings.textSize = larger }
                }
                .keyboardShortcut("=", modifiers: .command)
                .disabled(settings.textSize.stepped(by: 1) == nil)
                Button("Smaller Text") {
                    if let smaller = settings.textSize.stepped(by: -1) { settings.textSize = smaller }
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(settings.textSize.stepped(by: -1) == nil)
            }
        }
        // Wide enough that the rail sits at the left edge with the page beside
        // it rather than under it, and the reader's measure is centred in real
        // margins rather than filling a narrow window edge to edge. 720 was a
        // phone-shaped window on a desk: the rail took a tenth of it, and the
        // column had nowhere to be centred.
        //
        // The measure itself stays capped — see `ReaderView` — so a wider
        // window buys margin, not longer lines. That is the point: this is the
        // one screen where a reader can put the book down in the middle of
        // their desk and leave it open.
        .defaultSize(width: 1100, height: 860)
        #endif
    }
}

/// Resolves the reader's choice into a palette, once, for everything below.
///
/// A view modifier because the device's appearance has to be read inside a view:
/// read on the `App`, it kept its launch value, and turning the phone dark drew
/// white text on a page that had stayed white.
private struct ThemedModifier: ViewModifier {
    let preference: ThemePreference
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .environment(\.theme, preference.resolve(for: colorScheme))
            // Without this the app's own colours follow the chosen theme but
            // every system control — Form rows, pickers, toggles, the sheet
            // background — stays on the device appearance, so picking Dark
            // left half the UI light. System pins nothing, so it keeps
            // following the device.
            .preferredColorScheme(preference.pinnedColorScheme)
    }
}
