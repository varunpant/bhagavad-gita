//
//  BookPosture.swift
//  Gita
//

import SwiftUI

extension View {

    /// Tells `action` whether the hinge is partly open — the iPhone Duo held
    /// half open, like a book propped on a table.
    ///
    /// Apple's guidance is that hinge data drives interaction, never layout, so
    /// this is for quietening the chrome, not for moving pages: the pages come
    /// from the fold's reserved region whatever the hinge's angle. Reports
    /// nothing on every device without a hinge, and on the Mac.
    func onBookPostureChange(_ action: @escaping (Bool) -> Void) -> some View {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            return AnyView(background(HingeReader(action: action)))
        }
        #endif
        return AnyView(self)
    }
}

#if os(iOS)
import UIKit

/// The only UIKit in the feature: SwiftUI has no hinge modifier, and
/// `UIHingeInteraction` is how the system reports one.
@available(iOS 27.1, *)
private struct HingeReader: UIViewRepresentable {

    let action: (Bool) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.addInteraction(UIHingeInteraction { _, update in
            action(update.hinge?.status == .partiallyOpen)
        })
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
