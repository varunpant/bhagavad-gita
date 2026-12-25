//
//  ShlokaSanctuaryCard.swift
//  Gita
//
//  Illuminated Vedapuran Kumkum & Gold manuscript frame drawn purely in vector
//  SwiftUI paths, reading every colour exclusively from `Theme` roles.
//

import SwiftUI

/// Presents the main shloka inside a serene illuminated manuscript sanctuary
/// when the active theme enables `hasShlokaSanctuary` (Vedapuran).
///
/// In Light, Sepia, and Dark themes this renders the content directly with
/// zero added padding or chrome so those surfaces remain minimal.
struct ShlokaSanctuaryCard<Content: View>: View {

    let compact: Bool
    @ViewBuilder let content: () -> Content

    @Environment(\.theme) private var theme

    /// Horizontal inset added inside the golden frame (subtracted from `VerseFit` measure).
    static func horizontalInset(compact: Bool) -> CGFloat {
        compact ? 22 : 28
    }

    var body: some View {
        if theme.hasShlokaSanctuary {
            content()
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Self.horizontalInset(compact: compact))
                .padding(.vertical, compact ? 26 : 34)
                .background {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(theme.sanctuaryBackground)
                }
                .overlay {
                    SanctuaryGoldFrame(
                        borderColor: theme.sanctuaryBorder,
                        ornamentColor: theme.sanctuaryOrnament,
                        compact: compact
                    )
                    .allowsHitTesting(false)
                }
                .shadow(color: theme.sanctuaryShadow, radius: 18, x: 0, y: 10)
        } else {
            content()
        }
    }
}

// MARK: - Vector Hindu Illuminated Frame

/// Crisp Retina vector border with twin golden framing lines, vertical scribe
/// rules, four corner lotus-petal medallions, and top/bottom lotus finials.
private struct SanctuaryGoldFrame: View {

    let borderColor: Color
    let ornamentColor: Color
    let compact: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 80, h > 60 else { return }

            let outerInset: CGFloat = 1
            let innerInset: CGFloat = compact ? 7 : 9
            let outerRect = CGRect(x: outerInset, y: outerInset, width: w - outerInset * 2, height: h - outerInset * 2)
            let innerRect = CGRect(x: innerInset, y: innerInset, width: w - innerInset * 2, height: h - innerInset * 2)

            // Outer & inner golden borders
            context.stroke(
                Path(roundedRect: outerRect, cornerRadius: 20, style: .continuous),
                with: .color(borderColor),
                lineWidth: 1.15
            )
            context.stroke(
                Path(roundedRect: innerRect, cornerRadius: 14, style: .continuous),
                with: .color(borderColor.opacity(0.55)),
                lineWidth: 0.75
            )

            // Traditional double vertical manuscript scribe lines
            let ruleInset: CGFloat = compact ? 13 : 16
            let vPad: CGFloat = min(38, h * 0.22)
            var scribeLines = Path()
            for x in [ruleInset, ruleInset + 3.2, w - ruleInset - 3.2, w - ruleInset] {
                scribeLines.move(to: CGPoint(x: x, y: vPad))
                scribeLines.addLine(to: CGPoint(x: x, y: h - vPad))
            }
            context.stroke(scribeLines, with: .color(ornamentColor.opacity(0.28)), lineWidth: 0.7)

            // Four symmetrical corner lotus filigree medallions
            let cornerPad: CGFloat = innerInset + 7
            let petalScale: CGFloat = compact ? 0.78 : 1.0
            let corners: [(CGPoint, CGFloat)] = [
                (CGPoint(x: cornerPad, y: cornerPad), 45),
                (CGPoint(x: w - cornerPad, y: cornerPad), 135),
                (CGPoint(x: cornerPad, y: h - cornerPad), -45),
                (CGPoint(x: w - cornerPad, y: h - cornerPad), -135),
            ]
            for (origin, angle) in corners {
                drawCornerLotus(in: &context, at: origin, angleDegrees: angle, scale: petalScale)
            }

            // Centered top & bottom lotus-bud finials
            drawCenterFinial(in: &context, at: CGPoint(x: w / 2, y: innerInset), pointingDown: true, scale: petalScale)
            drawCenterFinial(in: &context, at: CGPoint(x: w / 2, y: h - innerInset), pointingDown: false, scale: petalScale)
        }
    }

    private func drawCornerLotus(
        in context: inout GraphicsContext,
        at origin: CGPoint,
        angleDegrees: CGFloat,
        scale: CGFloat
    ) {
        let petals: [(offset: CGFloat, length: CGFloat, width: CGFloat, opacity: Double)] = [
            (-30, 14 * scale, 5.2 * scale, 0.42),
            (30, 14 * scale, 5.2 * scale, 0.42),
            (0, 18 * scale, 6.4 * scale, 0.72),
        ]
        for p in petals {
            let path = lotusPetal(origin: origin, length: p.length, width: p.width, angleDegrees: angleDegrees + p.offset)
            context.fill(path, with: .color(ornamentColor.opacity(p.opacity)))
        }
        let dotR: CGFloat = 2.0 * scale
        let dot = Path(ellipseIn: CGRect(x: origin.x - dotR, y: origin.y - dotR, width: dotR * 2, height: dotR * 2))
        context.fill(dot, with: .color(ornamentColor.opacity(0.9)))
    }

    private func drawCenterFinial(
        in context: inout GraphicsContext,
        at center: CGPoint,
        pointingDown: Bool,
        scale: CGFloat
    ) {
        let inward: CGFloat = pointingDown ? 90 : -90
        // Flanking horizontal petals
        context.fill(
            lotusPetal(origin: CGPoint(x: center.x + 3 * scale, y: center.y), length: 14 * scale, width: 4.6 * scale, angleDegrees: 0),
            with: .color(ornamentColor.opacity(0.55))
        )
        context.fill(
            lotusPetal(origin: CGPoint(x: center.x - 3 * scale, y: center.y), length: 14 * scale, width: 4.6 * scale, angleDegrees: 180),
            with: .color(ornamentColor.opacity(0.55))
        )
        // Central lotus bud pointing inward
        context.fill(
            lotusPetal(origin: center, length: 10.5 * scale, width: 5.0 * scale, angleDegrees: inward),
            with: .color(ornamentColor.opacity(0.85))
        )
        // Central golden bindu diamond
        var diamond = Path()
        let r: CGFloat = 2.6 * scale
        diamond.move(to: CGPoint(x: center.x, y: center.y - r))
        diamond.addLine(to: CGPoint(x: center.x + r, y: center.y))
        diamond.addLine(to: CGPoint(x: center.x, y: center.y + r))
        diamond.addLine(to: CGPoint(x: center.x - r, y: center.y))
        diamond.closeSubpath()
        context.fill(diamond, with: .color(ornamentColor))
    }

    /// Pointed traditional Indian lotus petal (kamala-dala) oriented along `angleDegrees`.
    private func lotusPetal(origin: CGPoint, length: CGFloat, width: CGFloat, angleDegrees: CGFloat) -> Path {
        let rad = angleDegrees * .pi / 180
        let ca = cos(rad)
        let sa = sin(rad)
        func pt(_ lx: CGFloat, _ ly: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + lx * ca - ly * sa, y: origin.y + lx * sa + ly * ca)
        }
        let halfW = width * 0.5
        var path = Path()
        path.move(to: origin)
        path.addQuadCurve(to: pt(length, 0), control: pt(length * 0.45, halfW))
        path.addQuadCurve(to: origin, control: pt(length * 0.45, -halfW))
        path.closeSubpath()
        return path
    }
}
