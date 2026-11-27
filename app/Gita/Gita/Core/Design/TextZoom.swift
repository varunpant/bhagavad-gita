//
//  TextZoom.swift
//  Gita
//

import SwiftUI

/// The pinch, as arithmetic: which text size a pinch lands on, and how large
/// to draw the page while the fingers are still down.
///
/// A pinch is a ratio — 1.3 means the fingers are 30% further apart — and the
/// sizes are point sizes, so both are compared in points: the size the page
/// shows under the fingers against the three sizes it may settle on.
///
/// The same arithmetic as RigVeda's, over Gita's three sizes.
nonisolated enum TextZoom {

    /// How far past either end a pinch may stretch before it stops giving.
    static let overshoot: CGFloat = 1.08

    /// Body text in points at each Dynamic Type size — Apple's own table. Every
    /// reading role is `relativeTo:` a text style, and they all scale in close
    /// proportion to this one.
    static func bodyPoints(_ size: DynamicTypeSize) -> CGFloat {
        switch size {
        case .xSmall: 14
        case .small: 15
        case .medium: 16
        case .large: 17
        case .xLarge: 19
        case .xxLarge: 21
        case .xxxLarge: 23
        case .accessibility1: 28
        case .accessibility2: 33
        case .accessibility3: 40
        case .accessibility4: 47
        case .accessibility5: 53
        @unknown default: 17
        }
    }

    static func points(_ size: TextSize, system: DynamicTypeSize) -> CGFloat {
        bodyPoints(size.dynamicTypeSize(over: system))
    }

    /// How much larger than the system default the reading text is drawn —
    /// what `VerseFit` multiplies its point sizes by before measuring.
    static func scale(_ size: TextSize, system: DynamicTypeSize) -> CGFloat {
        points(size, system: system) / bodyPoints(.large)
    }

    /// The range a pinch from `start` can reach, as scales of the page now.
    static func range(from start: TextSize, system: DynamicTypeSize) -> ClosedRange<CGFloat> {
        let now = points(start, system: system)
        let smallest = points(TextSize.allCases.first ?? start, system: system)
        let largest = points(TextSize.allCases.last ?? start, system: system)
        return (smallest / now)...(largest / now)
    }

    /// The size a pinch lands on: whichever is nearest the size it shows.
    static func level(from start: TextSize, scale: CGFloat, system: DynamicTypeSize) -> TextSize {
        let limits = range(from: start, system: system)
        let shown = points(start, system: system)
            * min(max(scale, limits.lowerBound), limits.upperBound)
        // Nearest by ratio, not by points: 17 against 19 is a bigger step than
        // 47 against 53, and the eye reads it so.
        return TextSize.allCases.min { a, b in
            abs(log(points(a, system: system) / shown)) < abs(log(points(b, system: system) / shown))
        } ?? start
    }

    /// The scale to draw the page at mid-pinch: the fingers' own within the
    /// range, and stiffening past either end, so the reader feels the limit
    /// rather than meeting a wall.
    static func preview(from start: TextSize, scale: CGFloat, system: DynamicTypeSize) -> CGFloat {
        let limits = range(from: start, system: system)
        if scale > limits.upperBound {
            return limits.upperBound * pow(scale / limits.upperBound, 0.25)
        }
        if scale < limits.lowerBound {
            return limits.lowerBound * pow(scale / limits.lowerBound, 0.25)
        }
        return scale
    }

    /// Whether a pinch has pushed clearly past the smallest or the largest size.
    static func isPastEnd(from start: TextSize, scale: CGFloat, system: DynamicTypeSize) -> Bool {
        let limits = range(from: start, system: system)
        return scale > limits.upperBound * overshoot || scale < limits.lowerBound / overshoot
    }
}
