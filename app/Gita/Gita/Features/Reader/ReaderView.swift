//
//  ReaderView.swift
//  Gita
//

import SwiftUI
#if os(iOS)
import UIKit
#endif

/// One shloka at a time.
///
/// A horizontally paging scroll view: each page is exactly one verse, snapped to
/// the container edge. `LazyHStack` means only the pages either side of the
/// current one are built, so all 701 verses behave like one document without
/// ever rendering more than three.
struct ReaderView: View {
    @Environment(Library.self) private var library
    @Environment(Settings.self) private var settings
    @Environment(Drawer.self) private var drawer
    /// Not `progress` — that name is taken by the pager's rail position.
    @Environment(ReadingProgress.self) private var readingProgress
    @Environment(Bookmarks.self) private var bookmarks
    @Environment(\.theme) private var theme

    @State private var currentVerseID: Int?

    /// The reader's whole size, for deciding whether the chrome is one row or
    /// two, and the pager's — the band one page fills — with the fold in it.
    @State private var readerSize: CGSize = .zero
    @State private var pageGeometry = PageGeometry()
    /// The pager's frame in global space, for telling the drawer where the
    /// gutter is.
    @State private var pagerFrame: CGRect = .zero

    /// Where the gutter between two pages begins, in global space, or nil on
    /// one page: the crease of an open Duo, or the spine down the middle of a
    /// phone on its side. The pages are laid symmetrically about the pager's
    /// centre where there is no crease, so the spine starts a margin short of
    /// it.
    private var gutterX: CGFloat? {
        guard layout == .twoPage else { return nil }
        if let fold = pageGeometry.fold { return pagerFrame.minX + fold.lowerBound }
        return pagerFrame.midX - ReaderLayout.pageMargin
    }

    private var compactChrome: Bool {
        ReaderLayout.usesCompactChrome(height: readerSize.height)
    }

    /// The reader's own system text size. The reading size steps up from it,
    /// and only the pager is drawn at the result — see `TextSize`.
    @Environment(\.dynamicTypeSize) private var systemTypeSize

    /// The Dynamic Type size the pages are drawn at: the setting, not the
    /// size a pinch under way would land on — the pages lay out once, when
    /// the fingers lift, and are only *drawn* larger until then.
    private var readingType: DynamicTypeSize {
        settings.textSize.dynamicTypeSize(over: systemTypeSize)
    }

    /// One page or two, decided once here and handed down, so the page and
    /// the footer's switch cannot disagree.
    private var layout: ReaderLayout {
        ReaderLayout.make(
            size: pageGeometry.size,
            hasFold: pageGeometry.fold != nil,
            isPhone: Self.isPhone,
            isAccessibilitySize: readingType.isAccessibilitySize,
            preference: settings.twoPages
        )
    }

    private var offersTwoPages: Bool {
        ReaderLayout.offersTwoPages(
            size: pageGeometry.size,
            hasFold: pageGeometry.fold != nil,
            isPhone: Self.isPhone,
            isAccessibilitySize: readingType.isAccessibilitySize
        )
    }

    /// A phone, as opposed to an iPad or a Mac. The iPhone Duo is a phone.
    private static var isPhone: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone
        #else
        false
        #endif
    }

    /// The Duo held half open, like a book: the header and footer step back.
    @State private var isBookPosture = false

    // The pinch. See `zoomGesture`.
    @State private var pinch: Pinch?
    @State private var pinchScale: CGFloat = 1
    @State private var pinchAnchor: UnitPoint = .center
    @State private var isPinchLocked = false
    @State private var unlocking: Task<Void, Never>?

    /// The text size in play: where a pinch would land while one is under
    /// way, the setting otherwise.
    private var shownTextSize: TextSize { pinch?.level ?? settings.textSize }

    private var language: ReadingLanguage { settings.language }
    private var isDevanagari: Bool { language.isDevanagari }

    /// A verse asked for by a widget before the corpus finished loading.
    @State private var pendingDeepLink: (chapter: Int, sutra: Int)?

    /// Counts the verses gone to on purpose — a link, a bookmark, the
    /// contents — as against a page turned. The resize task compares it across
    /// its wait: see there.
    @State private var jumps = 0

    /// Chrome brought back by tapping an edge, and the task that hides it again.
    @State private var chromeRevealed = false
    @State private var hideChrome: Task<Void, Never>?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverRunning

    /// Chrome is hidden only when asked for, and never from VoiceOver — a
    /// control that cannot be found by touch cannot be found at all.
    private var chromeHidden: Bool {
        settings.immersiveReading && !chromeRevealed && !voiceOverRunning
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            switch library.state {
            case .loading:
                ProgressView()
                    .tint(theme.accent)
            case .failed(let message):
                ContentUnavailableView(
                    "Text unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text(message)
                )
            case .ready:
                reader
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { readerSize = $0 }
        .task { await library.load() }
        .onChange(of: library.state.isReady, initial: true) { _, isReady in
            guard isReady else { return }

            if currentVerseID == nil { currentVerseID = resumeTarget() }
            openPendingDeepLink()
            // Progress counts verses on its own, but completion needs a
            // denominator and a verse-to-chapter map, and both come from the
            // corpus rather than from anything the reader has saved.
            readingProgress.adopt(verses: library.verses, chapters: library.chapters)
        }
        // Counts the verse in front of the reader once it has been there long
        // enough to have been read rather than swiped past.
        .tracksReading(of: currentVerseID)
        .onOpenURL { url in
            // The parsing is in `DeepLink`, where it can be tested without
            // launching the app. What is left here is what only a view can do.
            switch DeepLink(url) {
            case .progress:
                drawer.open()
                drawer.panel = .progress

            case .verse(let chapter, let sutra):
                pendingDeepLink = (chapter, sutra)
                // A cold launch from a widget arrives before the corpus is in
                // memory, so the request is held until it is.
                if library.state.isReady { openPendingDeepLink() }

            case nil:
                break
            }
        }
        // The drawer has already put itself away — see `Drawer.requestVerse`.
        // All the reader does is take the request and clear it.
        .onChange(of: drawer.requestedVerseID) { _, requested in
            guard let requested else { return }
            jumps += 1
            currentVerseID = requested
            drawer.requestedVerseID = nil
        }
        // Switching the mode either way drops any pending hide, so the chrome
        // is never left mid-fade.
        .onChange(of: settings.immersiveReading) {
            hideChrome?.cancel()
            hideChrome = nil
            chromeRevealed = false
        }
        .onChange(of: currentVerseID) { previous, current in
            guard let current, previous != current else { return }

            // Saved on every move rather than on backgrounding: an app killed
            // from the switcher, or crashed, never gets a chance to save later,
            // and a single integer write is far cheaper than the risk.
            settings.lastVerseID = current

            // Every route to another verse — swipe, chevron, contents, a widget
            // link — passes through this one property, so the feedback belongs
            // here rather than at four call sites that could drift apart.
            guard previous != nil else { return }
            Haptics.pageTurn()
        }
    }

    // MARK: - Reader

    private var reader: some View {
        VStack(spacing: 0) {
            // On a phone turned sideways the header's two controls move into
            // the footer's row, and the header goes: two bars took a third of
            // the height a landscape phone has.
            if !chromeHidden, !compactChrome {
                header
                    .opacity(isBookPosture ? 0.25 : 1)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ScrollViewReader { pager in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(library.verses) { verse in
                        ShlokaPage(
                            verse: verse, language: language, settings: settings,
                            geometry: pageGeometry,
                            twoPages: layout == .twoPage,
                            fitScale: TextZoom.scale(settings.textSize, system: systemTypeSize)
                        )
                            .containerRelativeFrame(.horizontal)
                            .id(verse.id)
                    }
                }
                .scrollTargetLayout()
                // One finger turns a page; two never do. See `OneFingerPaging`.
                .background { OneFingerPaging() }
            }
            // Snap to each page, not to multiples of the scroll view's width.
            // `.paging` steps by the scroll view's full width, which on a phone
            // turned sideways includes the Dynamic Island's inset while each
            // page is only as wide as the safe area — the difference built up
            // page after page, and by chapter 2 the reader stopped between
            // two verses.
            .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
            // Two fingers down, and nothing scrolls: not the pager, and — the
            // modifier reaches every scroll view inside — not the page either.
            // Disabling a scroll view cancels a drag already under way, so the
            // first finger's head start cannot carry on into a page turn.
            .scrollDisabled(isPinchLocked)
            // The reading size, on the pages alone. The header and the footer
            // stay at the system size, so the controls never move under the
            // fingers that are resizing the text.
            .dynamicTypeSize(readingType)
            // The page follows the fingers while they are down, as a drawing:
            // nothing lays out again until they let go. Before the clip, so a
            // page drawn larger is still cut at the pager's edge.
            .scaleEffect(pinchScale, anchor: pinchAnchor)
            // A scroll view draws its content into the safe area either side,
            // so on a phone turned sideways the neighbouring verses showed in
            // the strips beside the Dynamic Island. The page ends where it ends.
            .clipped()
            // Anchored to the leading edge: a page is the full width of the
            // pager, so "where is this verse" only has one sensible answer,
            // and it is the answer kept when the width changes.
            .scrollPosition(id: $currentVerseID, anchor: .leading)
            // Measured here, on the pager, rather than inside each page: a page
            // moves while it is being swiped, and anything it measured about
            // itself — the fold above all — would slide with it and relay the
            // text on every frame of a page turn. The pager stands still.
            .onGeometryChange(for: PageGeometry.self) { PageGeometry($0) } action: {
                pageGeometry = $0
                if $0.fold != nil { settings.hasSeenFold = true }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pagerFrame = $0 }
            .simultaneousGesture(zoomGesture(pager))
            // A new width — a rotation, an unfold, a resized window — leaves the
            // paging offset where it was in the old points, which is part way
            // into some other verse. Put the reader back on the one it was on.
            //
            // Re-assigning `currentVerseID` does nothing here — it has not
            // changed, so `scrollPosition` has nothing to act on, and the pager
            // was left showing the end of one verse and the start of the next.
            // An explicit scroll does move it, and it has to wait a turn for
            // the pages to take their new width first.
            //
            // Keyed on the width, so a newer width cancels the wait for an
            // older one: dragging a Mac window's edge changes it every frame,
            // and a `Task` per change queued a scroll per frame.
            .task(id: pageGeometry.size.width) {
                // The verse is read before the wait, because during it the
                // offset drifts and the binding can follow it to another verse.
                guard let before = currentVerseID else { return }
                let jumpsBefore = jumps
                // After the rotation's own animation, which resizes the pages
                // over a third of a second and leaves the offset wherever it
                // was in the middle of that.
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                // But a verse gone to on purpose during the wait wins. Without
                // this a link that landed inside those 350ms was undone — the
                // header took the linked verse and the pager was scrolled back
                // to the old one — and that is every cold launch from a widget
                // or a shared link, because the first layout changes the width.
                guard let verse = jumps == jumpsBefore ? before : currentVerseID else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    pager.scrollTo(verse, anchor: .leading)
                }
            }
            }
            // A swipe at either end of the book turns no page, so `onChange`
            // never fires and the gesture feels ignored rather than answered.
            // This is the only place the reader can tell the difference between
            // "nothing happened" and "there is nothing there".
            //
            // Simultaneous, so the pager still scrolls normally underneath; the
            // drawer's own edge drag is excluded by where it starts, exactly as
            // `DrawerContainer.edgeDrag` decides it.
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        let horizontal = value.translation.width
                        guard abs(horizontal) > abs(value.translation.height),
                              !drawer.isCoveringReader,
                              !isPinchLocked,
                              value.startLocation.x > 40
                        else { return }

                        // Dragging left asks for the next verse, right for the
                        // previous one.
                        if neighbour(horizontal < 0 ? 1 : -1) == nil { Haptics.edge() }
                    }
            )
            .scrollIndicators(.hidden)
            // Double tap anywhere on the page to call the chrome back, so the
            // edge strips are a convenience rather than the only way in.
            //
            // Attached unconditionally and guarded inside: making the modifier
            // itself conditional would change the ScrollView's identity every
            // time the chrome came and went, which resets the scroll position
            // mid-read. Two taps rather than one because a single tap is how
            // you stop a fling, and stopping a fling must not summon the
            // toolbar.
            .onTapGesture(count: 2) {
                guard chromeHidden, !drawer.isCoveringReader else { return }
                revealChrome()
            }

            if !chromeHidden {
                footer
                    .opacity(isBookPosture ? 0.25 : 1)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onBookPostureChange { isBookPosture = $0 }
        .preference(key: ReaderGutterKey.self, value: gutterX)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: isBookPosture)
        // The reveal targets sit above the page rather than being part of it, so
        // a horizontal swipe still reaches the pager underneath and turning the
        // page never brings the chrome back — only a deliberate tap does.
        .overlay(alignment: .top) { revealEdge(.top) }
        .overlay(alignment: .bottom) { revealEdge(.bottom) }
        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: chromeHidden)
        #if os(macOS)
        // Focusable so the arrow keys reach the reader — but without the focus
        // ring AppKit would otherwise draw around the whole page, which reads as
        // a selection highlight rather than as chrome.
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        #endif
    }

    /// A tap strip along an edge, present only while the chrome is hidden.
    ///
    /// The bottom strip reaches into the safe area, because the home-indicator
    /// band is exactly where a thumb goes. The top one deliberately does not:
    /// taps in the status bar are consumed by the system before the app sees
    /// them, so a strip drawn up there would simply be dead.
    @ViewBuilder
    private func revealEdge(_ edge: Edge) -> some View {
        if chromeHidden {
            Color.clear
                .frame(height: 72)
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .onTapGesture { revealChrome() }
                .ignoresSafeArea(edges: edge == .bottom ? .bottom : [])
                .accessibilityHidden(true)
        }
    }

    /// Show the controls, then take them away again shortly — long enough to
    /// reach one, short enough not to become the normal state.
    private func revealChrome() {
        hideChrome?.cancel()
        chromeRevealed = true
        hideChrome = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            chromeRevealed = false
        }
    }

    private var header: some View {
        ZStack {
            Text(currentVerse.map { verse in
                isDevanagari
                    ? "अध्याय \(verse.chapter.devanagariDigits) · श्लोक \(verse.sutra.devanagariDigits)"
                    : "Chapter \(verse.chapter) · Verse \(verse.sutra)"
            } ?? " ")
                .font(.verseReference)
                .foregroundStyle(theme.textSecondary)
                .accessibilityHidden(true)

            HStack(spacing: 6) {
                menuButton
                Spacer()
                // Left of the bookmark, and nothing when there is nothing to
                // say: the meter is only on screen while a verse is being
                // counted or has just been marked.
                ReadMeter(isRead: currentVerseID.map(readingProgress.hasRead) ?? false)
                bookmarkButton
            }
            .padding(.horizontal, 10)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(theme.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(theme.divider)
                .frame(height: 1)
        }
    }

    /// Opens the rail — and is not drawn where there is none: on the iPhone
    /// Duo's front screen the rail's buttons are the system's toolbar. Kept as
    /// a 44pt gap there, so the reference above it stays centred.
    private var menuButton: some View {
        Button {
            drawer.open()
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 17, weight: .regular))
                // 44pt, Apple's minimum target. The bar keeps its height: its
                // padding gave up what the target took.
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.textSecondary)
        // Gone the instant the rail opens, with no animation of its own: the
        // rail's gear takes over on the same line, and watching this glyph slide
        // away underneath it was the distracting part.
        .opacity(drawer.isOpen || drawer.usesSystemControls ? 0 : 1)
        .animation(nil, value: drawer.isOpen)
        .disabled(drawer.usesSystemControls)
        .accessibilityHidden(drawer.usesSystemControls)
        .accessibilityIdentifier("menuButton")
        .accessibilityLabel("Menu")
    }

    private var footer: some View {
        VStack(spacing: 12) {
            ProgressBar(fraction: progress, height: 2, minimumWidth: 2)

            // Two layers, as in the header: the reference is centred on the
            // page itself, and the controls sit over it. Laying them out in one
            // row instead centres the *group*, so the reference slid sideways
            // whenever its width changed — which is exactly what the script
            // switch does to it (`1.1` against `१.१`), under the finger that
            // just tapped it.
            ZStack {
                // Plain text: the contents belongs to the rail now, and a
                // reference that silently opened a panel was a second, hidden
                // way in.
                Text(currentVerse?.reference(devanagari: isDevanagari) ?? "")
                    .font(.label)
                    .monospacedDigit()
                    .foregroundStyle(theme.textSecondary)
                    .accessibilityIdentifier("verseReference")

                HStack(spacing: 0) {
                    // The header's two controls, at the two ends of the row,
                    // when the header itself has gone.
                    if compactChrome, !drawer.usesSystemControls { menuButton.padding(.trailing, 8) }
                    stepButton(direction: -1, symbol: "chevron.left", label: "Previous verse")
                    sizeIndicator
                    Spacer()
                    if offersTwoPages { spreadButton }
                    languageButton
                    stepButton(direction: 1, symbol: "chevron.right", label: "Next verse")
                    if compactChrome {
                        ReadMeter(isRead: currentVerseID.map(readingProgress.hasRead) ?? false)
                            .padding(.leading, 8)
                        bookmarkButton
                    }
                }
            }
        }
        .padding(.horizontal, compactChrome ? 16 : 28)
        .padding(.top, compactChrome ? 8 : 16)
        .padding(.bottom, compactChrome ? 4 : 12)
    }

    /// The script switch again, in the footer the thumb is already at.
    ///
    /// The rail keeps the canonical one — this is not a second setting. Both
    /// write `settings.language`; what made the contents panel's old switcher
    /// wrong was that it held a *copy* of the language, not that there were two
    /// ways to reach it. Turning pages and changing script are the two things
    /// done most while reading, and the second of them was three taps away.
    ///
    /// It sits to the right, in the controls layer, rather than beside the
    /// reference: a button whose own width is fixed is still moved by anything
    /// it shares a centred row with.
    private var languageButton: some View {
        Button {
            Haptics.selection()
            settings.language = settings.language.toggled
            // Switching script is the control most likely to be tapped twice in
            // a row, so it puts the clock back rather than letting the chrome
            // fade out from under the second tap.
            if chromeRevealed { revealChrome() }
        } label: {
            Text(settings.language.toggled.icon)
                // The caption roles, not a pinned size: the glyph then grows
                // with the reference it is set against, and "अ" comes from the
                // bundled Devanagari face rather than the system fallback.
                .font(settings.language.toggled.isDevanagari ? .labelDevanagari : .label)
                .foregroundStyle(theme.textSecondary)
                // Fixed box, so "अ" and "A" — different widths at the same
                // point size — do not resize the control under the finger.
                .frame(width: 30, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(theme.divider, lineWidth: 1)
                )
                // The box stays small; the target is the full 44pt the chevrons
                // beside it already claim, so the footer does not grow a row.
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("footerLanguageToggle")
        .accessibilityLabel("Switch to \(settings.language.toggled.accessibilityName)")
    }

    /// Which of the four sizes is in use, and — while a pinch is under way —
    /// where it would land. For looking at; see `SizeIndicator`.
    private var sizeIndicator: some View {
        SizeIndicator(size: shownTextSize, isAdjusting: pinch != nil,
                      isDevanagari: isDevanagari)
    }

    /// One page or two, where two are possible: a phone on its side, or an
    /// open Duo held like a book. Writes the reader's choice, which then holds
    /// on every phone and every rotation until they change it.
    private var spreadButton: some View {
        let isSpread = layout == .twoPage
        return Button {
            Haptics.selection()
            settings.twoPages = !isSpread
            if chromeRevealed { revealChrome() }
        } label: {
            Image(systemName: isSpread ? "book.pages.fill" : "book.pages")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("spreadButton")
        .accessibilityLabel("Two pages")
        .accessibilityValue(isSpread ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }

    private var bookmarkButton: some View {
        let kept = currentVerse.map { bookmarks.contains($0.id) } ?? false

        return Button {
            guard let verse = currentVerse else { return }
            bookmarks.toggle(verse.id) ? Haptics.pageTurn() : Haptics.selection()
        } label: {
            Image(systemName: kept ? "bookmark.fill" : "bookmark")
                .font(.system(size: 17, weight: .regular))
                // The ramp itself when kept, not a flat sample of it: this is
                // the only place the page says a verse is kept, so it can
                // afford to be the brand rather than a yellow.
                .foregroundStyle(
                    kept ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(theme.textSecondary)
                )
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bookmarkButton")
        .accessibilityLabel(kept ? "Remove bookmark" : "Bookmark this verse")
    }

    private func stepButton(direction: Int, symbol: String, label: String) -> some View {
        Button {
            step(direction)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.accent)
        .disabled(neighbour(direction) == nil)
        .opacity(neighbour(direction) == nil ? 0.25 : 1)
        .accessibilityLabel(label)
    }

    // MARK: - Pinch

    /// Pinch to change the text size.
    ///
    /// The page scales smoothly under the fingers — a drawing, so nothing lays
    /// out mid-gesture — and a light tap marks each size it passes. On release
    /// it settles on the nearest of the three and lays out once, on the verse
    /// it started on.
    ///
    /// **It cannot turn a page.** One finger is never involved: a swipe goes to
    /// the pager exactly as before, because a pinch needs two. While two
    /// fingers are down the pager is locked, and it stays locked a moment after
    /// they lift: a pinch ends when the first finger leaves, and the one still
    /// down must not become a page turn. And a two-finger touch can nudge the
    /// pager before the pinch is recognised, so the reader is put back squarely
    /// on the verse it started on.
    private func zoomGesture(_ pager: ScrollViewProxy) -> some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.02)
            .onChanged { value in
                let system = systemTypeSize
                var current = pinch ?? Pinch(start: settings.textSize, page: currentVerseID)
                if pinch == nil {
                    isPinchLocked = true
                    unlocking?.cancel()
                }
                pinchAnchor = value.startAnchor
                pinchScale = TextZoom.preview(from: current.start, scale: value.magnification, system: system)

                let level = TextZoom.level(from: current.start, scale: value.magnification, system: system)
                if level != current.level {
                    current.level = level
                    Haptics.selection()
                }
                let pastEnd = TextZoom.isPastEnd(from: current.start, scale: value.magnification, system: system)
                if pastEnd, !current.isPastEnd { Haptics.edge() }
                current.isPastEnd = pastEnd
                pinch = current
            }
            .onEnded { _ in finishPinch(pager) }
    }

    private func finishPinch(_ pager: ScrollViewProxy) {
        guard let finished = pinch else { return }
        let system = systemTypeSize
        // The size on screen this instant, as the page will be laid out at the
        // landed size: the scale carries the difference, so letting go does
        // not jump — the page eases from where the fingers left it.
        let shown = TextZoom.points(finished.start, system: system) * pinchScale
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            if finished.level != settings.textSize {
                settings.textSize = finished.level
            }
            pinchScale = shown / TextZoom.points(finished.level, system: system)
            pinch = nil
        }
        unlocking = Task {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { pinchScale = 1 }
            if let page = finished.page {
                currentVerseID = page
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                    pager.scrollTo(page, anchor: .leading)
                }
            }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            isPinchLocked = false
        }
    }

    // MARK: - Position

    /// Both are dictionary lookups, and `currentVerse` derives from the index
    /// rather than searching again. `body` reads these several times per pass
    /// and re-runs on every frame of a page turn.
    private var currentIndex: Int? {
        currentVerseID.flatMap { library.index(of: $0) }
    }

    private var currentVerse: Verse? {
        guard let currentIndex else { return library.verses.first }
        return library.verses[currentIndex]
    }

    private var progress: Double {
        guard let currentIndex, library.verses.count > 1 else { return 0 }
        return Double(currentIndex) / Double(library.verses.count - 1)
    }

    private func neighbour(_ direction: Int) -> Verse? {
        guard let currentIndex else { return nil }
        return library.verses[safe: currentIndex + direction]
    }

    /// Where to open: where the reader left off, or the beginning.
    ///
    /// The saved verse is looked up rather than trusted — a content update can
    /// renumber ids, and resuming into nothing would leave a blank reader.
    private func resumeTarget() -> Int? {
        if settings.lastVerseID != 0, let saved = library.verse(id: settings.lastVerseID) {
            return saved.id
        }
        return library.verses.first?.id
    }

    private func openPendingDeepLink() {
        guard let target = pendingDeepLink else { return }
        pendingDeepLink = nil
        guard let verse = library.verses.first(
            where: { $0.chapter == target.chapter && $0.sutra == target.sutra }
        ) else { return }
        jumps += 1
        currentVerseID = verse.id
    }

    private func step(_ direction: Int) {
        guard let next = neighbour(direction) else { return }
        withAnimation(.snappy(duration: 0.28)) {
            currentVerseID = next.id
        }
    }
}

// MARK: - One page

private struct ShlokaPage: View {
    let verse: Verse
    let language: ReadingLanguage
    let settings: Settings
    let geometry: PageGeometry
    /// Two pages, as `ReaderLayout` decided for the whole reader.
    let twoPages: Bool
    /// How much larger than the default the text is drawn, for `VerseFit`.
    let fitScale: CGFloat
    @Environment(\.theme) private var theme

    /// Decoded once per page, not once per read.
    ///
    /// This is a `JSONDecoder` parse of the stored word list, and it was a
    /// computed property that `body` asked for twice — once to test emptiness,
    /// once to draw the list — for each of the three pages the pager keeps
    /// resident, on every pass. The comment here used to say "decoded once per
    /// body pass", which conceded the cost rather than removing it.
    ///
    /// `app/CLAUDE.md` on the reader: "Verse leaves must be cheap — no
    /// attributed-string building or date formatting inside `body`. Precompute
    /// on load." A `let` set when the page is made is that precomputation.
    private let words: [WordMeaning]
    private var isDevanagari: Bool { language.isDevanagari }

    init(
        verse: Verse, language: ReadingLanguage, settings: Settings,
        geometry: PageGeometry, twoPages: Bool, fitScale: CGFloat
    ) {
        self.verse = verse
        self.language = language
        self.settings = settings
        self.geometry = geometry
        self.twoPages = twoPages
        self.fitScale = fitScale
        self.words = verse.words(for: language)
    }

    /// Two pages only when there is something to put on the second one: with
    /// translation, meaning and word-by-word all switched off, a spread would
    /// be a shloka beside an empty page.
    private var layout: ReaderLayout {
        twoPages && showsAnythingBelowTheShloka ? .twoPage : .single
    }

    /// Word-by-word has a page of its own when it is on and this verse has it.
    private var showsWords: Bool { settings.showWordByWord && !words.isEmpty }

    var body: some View {
        // The page's own size, not the pager's. They differ: on a phone turned
        // sideways the pager runs under the Dynamic Island while each page is
        // only as wide as the safe area, and a spread drawn to the pager's
        // width spilled over both neighbours. The usual objection to
        // `GeometryReader` does not apply here: this is one verse, not a lazy
        // list whose laziness it would defeat.
        GeometryReader { proxy in
            switch layout {
            case .single:
                page(size: proxy.size)
            case .twoPage:
                spread(size: proxy.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
    }

    /// The fold in this page's coordinates.
    ///
    /// It is measured on the pager, which stands still, rather than here,
    /// where a mid-swipe page would see it slide and relay its text on every
    /// frame. The page sits centred in the pager — any inset is the same on
    /// both sides — so moving between the two is half the difference.
    private func fold(inPageOf width: CGFloat) -> ClosedRange<CGFloat>? {
        guard let fold = geometry.fold else { return nil }
        let shift = (geometry.size.width - width) / 2
        return (fold.lowerBound - shift) ... (fold.upperBound - shift)
    }

    // MARK: - Two pages

    /// An open book, each page scrolling on its own.
    ///
    /// With word-by-word on: the shloka with its translation and meaning on
    /// the leading page, every word on the trailing one — the verse read on
    /// the left, studied on the right, as RigVeda lays a mantra. With it off,
    /// the shloka alone on the left and what explains it on the right.
    ///
    /// Laid out around the fold where the device has one, so no line sits on
    /// the crease; around a hairline spine where it does not.
    private func spread(size: CGSize) -> some View {
        let fold = fold(inPageOf: size.width)
        let split = ReaderLayout.spread(width: size.width, fold: fold)
        let measure = split.leading - 2 * ReaderLayout.pageMargin

        return HStack(spacing: 0) {
            pageColumn(height: size.height) {
                VStack(spacing: 30) {
                    shloka(measure: measure)
                    if showsWords { prose; notYet }
                }
            }
            .frame(width: split.leading)

            // The spine. Drawn only where there is no real one: on a Duo the
            // hinge is already a line down the middle of the page.
            Group {
                if fold == nil {
                    Rectangle()
                        .fill(theme.divider)
                        .frame(width: 1)
                        .padding(.vertical, 28)
                } else {
                    Color.clear
                }
            }
            .frame(width: split.gutter)

            pageColumn(height: size.height) {
                VStack(spacing: 30) {
                    if showsWords {
                        wordList
                    } else {
                        prose
                        notYet
                    }
                    shareBar
                }
                .frame(maxWidth: 520)
            }
            .frame(width: split.trailing)
        }
    }

    /// One page of a spread: centred while it is shorter than the screen,
    /// scrolling once it is longer.
    private func pageColumn(height: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        ScrollView(.vertical) {
            content()
                .padding(.horizontal, ReaderLayout.pageMargin)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: height, alignment: .center)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - One page

    private func page(size: CGSize) -> some View {
        let minHeight = size.height
        // The column's own measure: capped at 560, less its 32pt margins.
        let measure = min(560, size.width - 64)
        return ScrollView(.vertical) {
            VStack(spacing: 30) {
                shloka(measure: measure)
                prose
                if settings.showWordByWord, !words.isEmpty { wordList }
                notYet
                shareBar
            }
            // A comfortable measure, centred — the text column never stretches
            // to fill a wide iPad or Mac window (specs.md section 13).
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.vertical, 36)
            // Centred in both modes. With most sections turned off — the shloka
            // and its meaning, say — a page is far shorter than the screen, and
            // top-aligned it hugged the header with the rest of the screen
            // empty. In normal reading the container is the band between the
            // header and the footer, so the verse centres in that; in immersive
            // it is the whole screen.
            //
            // `minHeight`, not `height`: a page longer than the screen grows
            // past it and scrolls as it always did.
            .frame(minHeight: minHeight, alignment: .center)
        }
        .scrollIndicators(.hidden)
    }

    /// Translation and meaning, whichever are switched on.
    @ViewBuilder
    private var prose: some View {
        if settings.showTranslation, let translation = verse.translation(for: language) {
            section(isDevanagari ? "अनुवाद" : "TRANSLATION", body: translation)
        }

        if settings.showMeaning, let meaning = verse.meaning(for: language) {
            section(isDevanagari ? "भावार्थ" : "MEANING", body: meaning)
        }
    }

    @ViewBuilder
    private var notYet: some View {
        if !verse.isEnriched, showsAnythingBelowTheShloka {
            notYetEnriched
        }
    }

    /// Last, under everything the reader has turned on. Sharing is what you
    /// do once you have finished with a verse, so the bar sits at the end of
    /// it rather than interrupting between the shloka and its translation.
    @ViewBuilder
    private var shareBar: some View {
        if settings.showShareBar {
            ShareBar(verse: verse, language: language)
                .padding(.top, 4)
        }
    }

    // MARK: - Blocks

    /// The shloka, stepped down until its longest word fits `measure` — see
    /// `VerseFit`. A word that cannot wrap and does not fit used to be broken
    /// mid-word with no mark at all.
    private func shloka(measure: CGFloat) -> some View {
        let fit = VerseFit(
            lines: verse.displayLines(for: language),
            devanagari: isDevanagari,
            measure: measure,
            scale: fitScale
        )
        return VStack(spacing: 14) {
            ForEach(Array(fit.lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.shloka(size: fit.size, devanagari: isDevanagari))
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(10)
            }
        }
        .frame(maxWidth: .infinity)
        // Nothing on the shloka itself — no glyph before its first line, no
        // rule under it. Both marked the verse by decorating the one thing on
        // the page that should carry no decoration; the header's bookmark
        // fills with the brand ramp instead, which is where the reader put the
        // mark in the first place.
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Chapter \(verse.chapter), verse \(verse.sutra)")
        .accessibilityValue(Text(spokenShloka))
    }

    /// A labelled block of prose — the translation and the explanation share
    /// this shape so they read as siblings rather than as two separate designs.
    private func section(_ title: String, body: String) -> some View {
        VStack(spacing: 10) {
            heading(title)
            Text(body)
                .font(isDevanagari ? .proseDevanagari : .proseLatin)
                .foregroundStyle(theme.textPrimary)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    /// Word and gloss, one pair per row, the boundary between them on the
    /// page's own centre line.
    ///
    /// A `Grid` keeps the two columns aligned to one shared boundary — rows in a
    /// stack of HStacks would each size independently and the glosses would
    /// stagger.
    ///
    /// **Both columns are flexible and equal**, which is what puts that
    /// boundary in the middle and keeps it there. The word column used to be a
    /// fixed 150pt and the gloss column its natural width, with the whole grid
    /// centred as a block; that centres the *table* but not the *gutter*. With
    /// a 150pt column in a 376pt measure the boundary fell 42pt left of centre,
    /// so every short word sat left of the middle and every gloss leaned right
    /// of it — and because the grid's width came from the longest gloss, the
    /// whole arrangement shifted whenever the face or the wording changed. It
    /// moved visibly when the Latin face became Inter, whose glosses set wider
    /// than Georgia's at the same size. Two equal halves cannot drift: words
    /// end at the centre, meanings begin there, in either script and at every
    /// text size.
    ///
    /// The grid must not carry `.fixedSize(horizontal: true)`. That tells it to
    /// take its *ideal* width and ignore the width it was offered — in
    /// Devanagari the ideal fits a phone and nobody noticed, but the English
    /// transliteration is sandhi-compounded into single 30-character words, so
    /// the grid drew itself far wider than the screen and the list hung off
    /// both edges.
    private var wordList: some View {
        VStack(spacing: 14) {
            heading(isDevanagari ? "शब्दार्थ" : "WORD BY WORD")

            Grid(alignment: .top, horizontalSpacing: 18, verticalSpacing: 12) {
                ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                    GridRow {
                        Text(word.w)
                            .font(isDevanagari ? .wordDevanagari : .wordLatin)
                            .foregroundStyle(theme.accent)
                            .multilineTextAlignment(.trailing)
                            .gridColumnAlignment(.trailing)
                            // Half the measure, and wrapping inside it rather
                            // than pushing the row wider. Devanagari words are
                            // short; their transliterations are sandhi-compounded
                            // — "kārpaṇya-doṣa-upahata-svabhāvaḥ" is one word —
                            // and a column sized to *that* would leave the
                            // meanings a ribbon.
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(word.m)
                            .font(isDevanagari ? .glossDevanagari : .glossLatin)
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .gridColumnAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity)
            // Position is the row identity, so the two languages' lists must not
            // be diffed against each other — rebuild outright on a switch.
            .id(language)
        }
        .frame(maxWidth: .infinity)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.label)
            .tracking(1.2)
            .foregroundStyle(theme.textSecondary)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(theme.divider)
                    .frame(height: 1)
                    .offset(y: 6)
            }
    }

    /// With every switch off, an un-enriched verse looks exactly like an
    /// enriched one — so the "not generated yet" note would be noise.
    private var showsAnythingBelowTheShloka: Bool {
        settings.showTranslation || settings.showMeaning || settings.showWordByWord
    }

    private var notYetEnriched: some View {
        Text(isDevanagari
             ? "इस श्लोक का अनुवाद और शब्दार्थ अभी तैयार नहीं हुआ है।"
             : "Translation and word meanings for this verse have not been generated yet.")
            .font(isDevanagari ? .labelDevanagari : .label)
            .foregroundStyle(theme.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.top, 8)
    }

    /// Tagging the value as Sanskrit makes VoiceOver reach for a Devanagari
    /// voice instead of reading the shloka with an English one. SwiftUI has no
    /// `.accessibilityLanguage` modifier — the language rides on the string.
    private var spokenShloka: AttributedString {
        var text = AttributedString(verse.sanskrit)
        text.languageIdentifier = "sa"
        return text
    }
}

// MARK: - Page geometry

/// The band one page fills, and where the fold crosses it, if anywhere.
///
/// Read from the pager — which stands still while the pages move — and
/// handed to every page, so a page never measures itself mid-swipe.
nonisolated struct PageGeometry: Equatable, Sendable {
    var size: CGSize = .zero
    /// The fold's horizontal extent in the pager's own coordinates: the Duo's
    /// hinge, which iOS 27.1 reports as a "division" reserved region. `nil`
    /// on every device without one, and before the region has arrived — it
    /// comes a few layout passes late, which is why this is re-read on every
    /// geometry change rather than once.
    var fold: ClosedRange<CGFloat>?

    init() {}

    init(_ proxy: GeometryProxy) {
        size = proxy.size
        fold = Self.fold(in: proxy)
    }

    static func fold(in proxy: GeometryProxy) -> ClosedRange<CGFloat>? {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            // Inactive as well as active: a Duo lying flat still has a crease
            // down the middle of the glass, and text across it reads badly
            // whether or not the hinge is bent.
            let regions = proxy.reservedRegions(kind: .division, options: .includeInactive)
            // Only a fold that runs top to bottom splits a page into two; one
            // across the middle (the open Duo held in portrait) is left alone.
            guard let frame = regions.first(where: { $0.frame.height >= $0.frame.width })?.frame,
                  frame.width > 0, frame.width < proxy.size.width / 3
            else { return nil }
            return frame.minX ... frame.maxX
        }
        #endif
        return nil
    }
}

// MARK: - Gutter

/// Where the gutter between two pages begins, in global space, reported up
/// from the reader so the drawer can keep its rail and panels to the left page.
struct ReaderGutterKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = value ?? nextValue()
    }
}

// MARK: - One finger pages

#if os(iOS)
/// Makes the pager's own swipe a one-finger gesture.
///
/// A pinch is rarely symmetrical — the thumb stays, the finger moves — so the
/// point between the two fingers slides sideways, which a scroll view can
/// read as the start of a swipe before the pinch has been recognised.
/// Locking the pager once the pinch is under way (`isPinchLocked`) is too late
/// for that. A pan that only ever counts one finger cannot start on two, so
/// the pinch gets every two-finger touch and the swipe every one-finger one.
///
/// SwiftUI has no modifier for it, so this finds the pager from inside its
/// own content: the nearest scroll view above it. The page's own vertical
/// scroll views are below it and are left as they are.
private struct OneFingerPaging: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ uiView: Probe, context: Context) {}

    final class Probe: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            isUserInteractionEnabled = false
            var view = superview
            while let current = view, !(current is UIScrollView) { view = current.superview }
            (view as? UIScrollView)?.panGestureRecognizer.maximumNumberOfTouches = 1
        }
    }
}
#else
/// The Mac pages with a trackpad's two-finger swipe, which is not a pinch.
private struct OneFingerPaging: View {
    var body: some View { Color.clear }
}
#endif

// MARK: - Pinch

/// A pinch under way: the size it started from, the size it would land on now,
/// and the verse it began on.
private struct Pinch {
    let start: TextSize
    let page: Int?
    var level: TextSize
    var isPastEnd = false

    init(start: TextSize, page: Int?) {
        self.start = start
        self.page = page
        self.level = start
    }
}

// MARK: - Helpers

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
