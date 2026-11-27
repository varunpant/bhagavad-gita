//
//  SizeIndicator.swift
//  Gita
//

import SwiftUI

/// Which of the four reading sizes is in use: four small numbered squares,
/// growing left to right, the one in use dark and the rest grey.
///
/// For looking at, not for pressing — the size is changed by a pinch on the
/// page, by ⌘= and ⌘− on the Mac, or in Settings. When it changes all four come
/// out, so the reader can see where they are on the scale; a moment after the
/// last change the other three go, and only the one in use stays.
///
/// RigVeda's indicator, opening the other way: it takes the room of one square
/// and draws the others out to its **right**, over the empty footer between it
/// and the centred reference — to the left is the previous-verse chevron, which
/// it must never cover. Nothing else in the footer moves when it opens.
struct SizeIndicator: View {

    let size: TextSize
    /// Held open while a pinch is under way, whatever the timer says.
    var isAdjusting = false
    let isDevanagari: Bool

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isOpen = false
    @State private var closing: Task<Void, Never>?

    /// The side of each square, smallest to largest.
    private static let sides: [CGFloat] = [11, 13.5, 16, 18.5]
    private static let slot: CGFloat = 24
    /// How long the full scale stays out after the last change.
    private static let linger: Duration = .seconds(1.2)

    private var showsAll: Bool { isOpen || isAdjusting }

    var body: some View {
        Color.clear
            .frame(width: Self.slot, height: Self.slot)
            .overlay(alignment: .leading) {
                HStack(alignment: .center, spacing: showsAll ? 5 : 0) {
                    ForEach(TextSize.allCases) { level in
                        square(level)
                    }
                }
                .padding(.leading, (Self.slot - side(size)) / 2)
                .fixedSize()
            }
            // The 44pt row the chevrons already claim, so the footer does not
            // change height for it.
            .frame(width: 44, height: 44)
            .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: showsAll)
            .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: size)
            .onChange(of: size) { open() }
            .onChange(of: isAdjusting) { _, adjusting in
                // Let go: linger, then fold back to the one in use.
                if !adjusting { open() }
            }
            .onDisappear { closing?.cancel() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Text size")
            .accessibilityValue("\(size.number) of 4, \(size.displayName)")
            .accessibilityIdentifier("sizeIndicator")
    }

    private func side(_ level: TextSize) -> CGFloat {
        Self.sides[level.number - 1]
    }

    private func square(_ level: TextSize) -> some View {
        let isCurrent = level == size
        let shown = isCurrent || showsAll
        let side = side(level)
        return RoundedRectangle(cornerRadius: side * 0.22, style: .continuous)
            .fill(isCurrent ? theme.textPrimary : theme.divider)
            .overlay {
                Text(isDevanagari ? level.number.devanagariDigits : "\(level.number)")
                    .font(.system(size: side * 0.62, weight: .semibold, design: .rounded))
                    .foregroundStyle(isCurrent ? theme.background : theme.textSecondary)
                    .minimumScaleFactor(0.5)
            }
            .frame(width: shown ? side : 0, height: side)
            .opacity(shown ? 1 : 0)
    }

    private func open() {
        isOpen = true
        closing?.cancel()
        closing = Task {
            try? await Task.sleep(for: Self.linger)
            guard !Task.isCancelled else { return }
            isOpen = false
        }
    }
}
