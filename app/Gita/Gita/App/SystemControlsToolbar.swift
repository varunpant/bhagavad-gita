//
//  SystemControlsToolbar.swift
//  Gita
//

import SwiftUI

extension View {
    /// The rail's buttons as a system toolbar, on the screens where iOS stacks
    /// its bars down one side — the iPhone Duo's front screen. See
    /// `onSystemControlsChange` for where that is, and `Drawer.usesSystemControls`
    /// for what the rail does meanwhile.
    ///
    /// `isEnabled` holds the toolbar back while the splash or the welcome is up.
    func systemControlsToolbar(isEnabled: Bool) -> some View {
        modifier(SystemControlsToolbar(isEnabled: isEnabled))
    }
}

private struct SystemControlsToolbar: ViewModifier {
    @Environment(Drawer.self) private var drawer
    @Environment(\.theme) private var theme
    let isEnabled: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        // A toolbar needs a navigation container to hold it. Nothing is ever
        // pushed: the reader has no navigation, only panels.
        NavigationStack {
            content
                .toolbar {
                    if #available(iOS 27.1, *), drawer.usesSystemControls, isEnabled {
                        RailToolbarItems(drawer: drawer, tint: theme.accent)
                    }
                }
                // Everywhere else the bar would be an empty strip across the
                // top of the page.
                .toolbar(drawer.usesSystemControls ? .automatic : .hidden, for: .navigationBar)
        }
        .onSystemControlsChange { drawer.usesSystemControls = $0 }
        #else
        content
        #endif
    }

}

#if os(iOS)
/// The rail, top to bottom: the four about the book, then a gap, then the two
/// about the app.
@available(iOS 27.1, *)
private struct RailToolbarItems: ToolbarContent {
    let drawer: Drawer
    /// The theme's accent, for the open panel's button — the system's blue
    /// would be the only blue in the app.
    let tint: Color

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .bottomBar) {
            panelToggle(.contents)
            Button("Search", systemImage: "magnifyingglass") { drawer.search() }
            panelToggle(.bookmarks)
            panelToggle(.progress)
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItemGroup(placement: .bottomBar) {
            panelToggle(.help)
            panelToggle(.settings)
        }
    }

    /// The panel's own button, on while its panel is showing — the rail's
    /// ring, in the system's own selected style.
    private func panelToggle(_ destination: Drawer.Destination) -> some View {
        Toggle(isOn: Binding(
            get: { drawer.panel == destination },
            set: { _ in drawer.togglePanel(destination) }
        )) {
            Label(destination.noun, systemImage: destination.symbol)
        }
        .tint(tint)
    }
}
#endif
