//
//  SystemControls.swift
//  Gita
//

import SwiftUI

extension View {

    /// Tells `action` whether the window is on the iPhone Duo's front screen,
    /// where the reader's menu belongs in the system's own column of controls
    /// rather than in the rail.
    ///
    /// Two facts, both the system's rather than a guess from the screen's size:
    ///
    /// - `toolbarVerticalEdge` is set wherever iOS stacks the bars down one
    ///   side — the closed Duo, and the open one held on its side;
    /// - a `.division` reserved region (the crease, active or not) is under
    ///   the window only on the open screen.
    ///
    /// So a vertical bar with no crease is the front screen. The open screen
    /// keeps the rail, which lies over the left page there. Reports `false`
    /// on every other device and on the Mac.
    func onSystemControlsChange(_ action: @escaping (Bool) -> Void) -> some View {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            return AnyView(background(SystemControlsReader(action: action)))
        }
        #endif
        return AnyView(self)
    }
}

/// The rule itself, apart from the views that measure it, so it can be tested
/// as a table.
nonisolated enum SystemControls {
    static func applies(hasVerticalBar: Bool, hasFold: Bool) -> Bool {
        hasVerticalBar && !hasFold
    }
}

#if os(iOS)
@available(iOS 27.1, *)
private struct SystemControlsReader: View {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    let action: (Bool) -> Void

    var body: some View {
        GeometryReader { proxy in
            let hasFold = !proxy.reservedRegions(kind: .division, options: .includeInactive).isEmpty
            let applies = SystemControls.applies(hasVerticalBar: verticalEdge != nil, hasFold: hasFold)
            Color.clear
                .onChange(of: applies, initial: true) { _, applies in action(applies) }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
#endif
