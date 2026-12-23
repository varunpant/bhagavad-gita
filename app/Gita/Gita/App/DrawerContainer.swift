//
//  DrawerContainer.swift
//  Gita
//

import SwiftUI

/// A permanent left rail that the content slides off to reveal.
///
/// The content is **offset**, never re-laid-out: opening the rail must not
/// re-wrap a single line of the verse. Text that runs past the right edge is
/// clipped by the screen, which is the point — the page moves aside rather than
/// reflowing around the rail.
///
/// The rail keeps its marigold gradient in every theme. It is the one piece of
/// brand in the running app, and it is deliberate rather than a stray colour.
struct DrawerContainer<Content: View>: View {
    @Environment(Drawer.self) private var drawer
    @Environment(Settings.self) private var settings
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// No rail on the iPhone Duo's front screen — its buttons are in the
    /// system's column there — so nothing is inset for one.
    private var railInset: CGFloat { drawer.usesSystemControls ? 0 : railWidth }
    private let railWidth: CGFloat = 72

    /// A rail row where the full column fits (matches RigVeda's airy rhythm).
    private let railRowHeight: CGFloat = 60
    /// A rail row on a short screen — an open Duo or a phone on its side —
    /// where the full column is taller than the screen. The touch floor
    /// exactly. These used to shrink to 38pt, under Apple's 44.
    private let compactRowHeight: CGFloat = 44

    private let content: Content

    /// Where the gutter between two pages begins, in global space, reported
    /// up by the reader (`ReaderGutterKey`) — the crease of an open Duo, or the
    /// spine of two pages on a phone on its side. With one, the rail and its
    /// panels take the left page and the page does not slide: sliding it would
    /// push the left page's text across the gutter, and the verse on the right
    /// page stays readable while a panel is open.
    @State private var gutter: CGFloat?
    /// The container's own leading edge in global space, to measure from.
    @State private var originX: CGFloat = 0

    private var leftPageWidth: CGFloat? {
        gutter.map { $0 - originX }.flatMap { $0 > railWidth ? $0 : nil }
    }

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .leading) {
            // Behind everything, so the rounded corners of the open page reveal
            // the reading background rather than the bare window, which showed
            // as grey rectangles above and below the page. The rail is the only
            // coloured surface; the space around the page stays the theme's.
            theme.background.ignoresSafeArea()

            // Under the page, which slides aside to reveal it — except on an
            // open Duo, where the page stays put and the rail is laid over it.
            if leftPageWidth == nil, !drawer.usesSystemControls {
                rail
            }

            // Offset only — no clip. Clipping the page meant animating how much
            // of it was cut, and because the page paints past its own bounds to
            // fill the status bar, that cut travelled visibly across the top as
            // the rail opened. Nothing is gained by it: a white page on a white
            // background has no corner to see.
            content
                .disabled(drawer.isCoveringReader)
                // Ordered before the offset on purpose. `offset` moves a view
                // without changing its layout bounds, so an overlay added after
                // it still covers the original full-screen frame — including the
                // rail, whose taps it then swallowed. Applied first, the dismiss
                // layer travels with the page and leaves the rail alone.
                .overlay {
                    if drawer.panel != nil, leftPageWidth != nil || drawer.usesSystemControls {
                        // The page is behind the panel and takes no touches — not
                        // even one to close (that is the panel's own ✕). Dimmed
                        // only beside two pages (`leftPageWidth != nil`); on a
                        // single-page screen the panel covers the page and a scrim
                        // here would show as a grey band across the status bar.
                        theme.scrim
                            .opacity(leftPageWidth == nil ? 0 : 1)
                            .ignoresSafeArea()
                            .contentShape(.rect)
                            .onTapGesture {}
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    } else if drawer.isOpen {
                        Color.black.opacity(0.001)
                            .contentShape(.rect)
                            .onTapGesture { drawer.close() }
                            .accessibilityLabel("Close menu")
                            .accessibilityAddTraits(.isButton)
                    }
                }
                // No drop shadow: cast around the whole page it smudged grey
                // onto the background above and below the rounded corners. The
                // separation the rail needs is only along the page's left edge,
                // so that is the only place anything is drawn — ordered before
                // the offset so it travels with that edge.
                .overlay(alignment: .leading) {
                    if drawer.isOpen, leftPageWidth == nil {
                        LinearGradient(
                            colors: [.black.opacity(0.10), .clear],
                            startPoint: .leading, endPoint: .trailing
                        )
                        .frame(width: 12)
                        .allowsHitTesting(false)
                    }
                }
                .offset(x: drawer.isOpen && leftPageWidth == nil ? railInset : 0)

            // One column, to the right of the rail, clipped to itself.
            //
            // The panel used to be a full-screen view with leading padding, so
            // sliding it moved that whole frame — and it swept across the rail
            // on its way in and out. Clipped to its own column it slides out
            // from under the rail instead, which is what the eye expects.
            ZStack {
                switch drawer.panel {
                case .settings:
                    SettingsView(showsChrome: false, onClose: { drawer.panel = nil })
                        .transition(.move(edge: .leading))
                case .contents:
                    TableOfContentsView(
                        currentVerse: library.verse(id: settings.lastVerseID),
                        onSelect: { drawer.requestVerse($0.id) },
                        onClose: { drawer.panel = nil }
                    )
                    .transition(.move(edge: .leading))
                case .bookmarks:
                    BookmarksView(
                        onSelect: { drawer.requestVerse($0.id) },
                        onClose: { drawer.panel = nil }
                    )
                    .transition(.move(edge: .leading))
                case .progress:
                    ReadingProgressView(
                        onSelect: { drawer.requestVerse($0.id) },
                        onClose: { drawer.panel = nil }
                    )
                    .transition(.move(edge: .leading))
                case .help:
                    HelpView(onClose: { drawer.panel = nil })
                        .transition(.move(edge: .leading))
                case nil:
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Paint the panel's reading ground cleanly up behind the top status
            // bar too, so neither a dimmed two-page scrim nor bare chrome shows
            // as a grey strip above PanelHeader.
            .background {
                if drawer.panel != nil {
                    theme.background.ignoresSafeArea(edges: .top)
                }
            }
            .clipped()
            // On an open Duo the panel ends at the crease.
            .frame(maxWidth: leftPageWidth.map { max($0 - railInset, 0) } ?? .infinity)
            .padding(.leading, railInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ignoresSafeArea(edges: drawer.usesSystemControls ? .bottom : [.bottom, .trailing])
            .allowsHitTesting(drawer.panel != nil)
            .zIndex(1)

            if leftPageWidth != nil, drawer.isOpen {
                rail
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }
        }
        .onPreferenceChange(ReaderGutterKey.self) { gutter = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { originX = $0 }
        .animation(reduceMotion ? nil : .snappy(duration: 0.32), value: drawer.isOpen)
        .animation(reduceMotion ? nil : .snappy(duration: 0.30), value: drawer.panel)
        .gesture(edgeDrag, isEnabled: !drawer.usesSystemControls)
    }

    /// Drag in from the left edge to open, and back to close — the gesture
    /// people already expect from a drawer, so the button is not the only way.
    private var edgeDrag: some Gesture {
        DragGesture(minimumDistance: 18)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = abs(value.translation.height)
                guard abs(horizontal) > vertical else { return }   // ignore a scroll

                if horizontal > 40, value.startLocation.x < 40 {
                    drawer.open()
                } else if horizontal < -40, drawer.isOpen {
                    drawer.close()
                }
            }
    }

    // MARK: - Rail

    /// Three steps: the full column; the same at touch-floor spacing, which
    /// fits an open Duo on its side; and that, scrolling, on a phone on its
    /// side. A scroll with no sign of itself reads as a column cut off at the
    /// gear — so the indicator flashes as the rail opens.
    private var rail: some View {
        ViewThatFits(in: .vertical) {
            railColumn(row: railRowHeight)
            railColumn(row: compactRowHeight)
            ScrollView(.vertical) { railColumn(row: compactRowHeight) }
                .scrollIndicatorsFlash(onAppear: true)
        }
        .frame(width: railWidth)
        .frame(maxHeight: .infinity)
        // The gradient bleeds into the status bar and the home indicator; the
        // icons stay inside the safe area, or the top one collides with the clock.
        .background(Brand.gradient.ignoresSafeArea())
        .accessibilityHidden(!drawer.isOpen)
    }

    private func railColumn(row: CGFloat) -> some View {
        let compact = row < railRowHeight
        return VStack(spacing: 0) {
            // The way out, level with the menu icon it replaced (matching RigVeda).
            Button { drawer.close() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .frame(width: railWidth)
            .padding(.top, 4)
            .accessibilityIdentifier("railClose")
            .accessibilityLabel("Close menu")

            Spacer()

            panelButton(.contents, row: row)
            railButton("magnifyingglass", label: "Search", row: row) { drawer.search() }

            panelButton(.bookmarks, row: row)

            panelButton(.progress, row: row)

            // The script switch lives here rather than in the reader's header:
            // it changes the whole app, which is what the rail is for, and the
            // header is left to the verse.
            Button {
                Haptics.selection()
                settings.language = settings.language.toggled
            } label: {
                Text(settings.language.toggled.icon)
                    // Same size and weight as the symbols above it. SF Symbols
                    // are drawn to the cap height of text at the same point
                    // size, so matching the font is what makes the letter sit
                    // in the column at the same optical size as the glyphs.
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(.white)
                    .frame(width: railWidth, height: row)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("languageToggle")
            .accessibilityLabel("Switch to \(settings.language.toggled.accessibilityName)")

            Spacer()

            // Help, beside Settings at the foot: both are about the app rather
            // than about the book, which is what the rest of the rail is for.
            //
            // This was the welcome slider, opened as a full-screen cover. A
            // nine-page introduction is the wrong answer to "what does this
            // button do" — it is a fixed sequence that has to be walked, where
            // the question is a lookup. The introduction is still available,
            // from Settings; the rail now holds the reference.
            panelButton(.help, row: row)

            // Settings sits at the foot rather than at the head. At the top it
            // was level with the status bar and the reader's own header, which
            // is the hardest place on the rail to see and the furthest from a
            // thumb; down here it is next to the only other control that is
            // about the app rather than about the book.
            panelButton(.settings, row: row)

            // A hairline between the two, so the gear reads as the last of the
            // controls rather than as part of the mark below it.
            Rectangle()
                .fill(.white.opacity(0.28))
                .frame(width: 22, height: 1)
                .padding(.vertical, compact ? 6 : 14)

            // The mark closes the rail: the bottom of the rail is where a thumb
            // rests, and it needs something to do.
            Button { drawer.close() } label: {
                Text(verbatim: "ग")
                    .font(.custom(Fonts.devanagari, size: 30).weight(.light))
                    .foregroundStyle(.white.opacity(0.95))
                    .frame(width: railWidth, height: row)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close menu")
            .padding(.bottom, compact ? 4 : 22)
        }
        .frame(width: railWidth)
    }

    /// A rail button for a panel. It keeps its own icon whether or not its
    /// panel is open, and the open one wears a ring.
    ///
    /// The icon used to turn into a cross instead, which made the rail a column
    /// of identical glyphs where one of them had quietly changed job — and put
    /// the way out of a panel on the opposite edge of the screen from the
    /// panel. Closing now happens in the panel's own top right corner; this
    /// says only which panel you are in.
    private func panelButton(_ destination: Drawer.Destination, row: CGFloat) -> some View {
        railButton(
            destination.symbol,
            label: destination.noun,
            isSelected: drawer.panel == destination,
            row: row
        ) {
            drawer.togglePanel(destination)
        }
    }

    private func railButton(
        _ symbol: String,
        label: String,
        isSelected: Bool = false,
        row: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(.white)
                .frame(width: railWidth, height: row)
                .background {
                    // A ring, not a fill: the rail is a saffron gradient, and a
                    // solid white block on it reads as a hole. Circular to match
                    // the circled numerals in the contents and the progress
                    // panels, so the whole app rings a selected thing the same
                    // way.
                    if isSelected {
                        Circle()
                            .stroke(.white, lineWidth: 1.5)
                            .frame(width: 44, height: 44)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

}
