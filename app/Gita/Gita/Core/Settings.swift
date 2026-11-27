//
//  Settings.swift
//  Gita
//

import Foundation
import Observation
import OSLog
import SwiftUI

/// Which theme the reader asked for. Distinct from `Theme`, which is the
/// resolved palette — "System" is a preference, never a palette.
enum ThemePreference: String, CaseIterable, Identifiable, Sendable {
    case system, light, sepia, dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .sepia: "Sepia"
        case .dark: "Dark"
        }
    }

    func resolve(for colorScheme: ColorScheme) -> Theme {
        switch self {
        case .system: Theme.resolved(for: colorScheme)
        case .light: .light
        case .sepia: .sepia
        case .dark: .dark
        }
    }
}

/// Reading text size: the reader's own system text size, or one or three
/// Dynamic Type steps above it.
///
/// Rides on Dynamic Type rather than reinventing scaling — every font role is
/// declared with `relativeTo:`, so one setting moves the shloka, the prose and
/// the glosses together and in proportion.
///
/// **Only the reading page follows it.** The header, the footer, the rail and
/// the panels stay at the system size, so the controls never move under the
/// fingers that are pinching the text. It used to be applied at the app's
/// root, which also *replaced* the system size outright: a reader who had set
/// larger text in iOS got the app's ladder instead of theirs.
///
/// Three sizes, not four. Small went: the complaint about the page was that it
/// read too small and too light, and nobody asked for it to be smaller than
/// the system's own default. A reader saved on Small opens on Medium.
nonisolated enum TextSize: String, CaseIterable, Identifiable, Sendable {
    case medium, large, extraLarge

    var id: String { rawValue }

    /// A stored value, including the four-size ladder this replaced.
    init?(stored raw: String) {
        if raw == "small" { self = .medium; return }
        self.init(rawValue: raw)
    }

    var displayName: String {
        switch self {
        case .medium: "Medium"
        case .large: "Large"
        case .extraLarge: "Extra Large"
        }
    }

    /// Dynamic Type steps above the reader's system size. At the system
    /// default these are the sizes the app has always drawn: Large, Extra
    /// Large, Extra Extra Extra Large.
    var steps: Int {
        switch self {
        case .medium: 0
        case .large: 1
        case .extraLarge: 3
        }
    }

    /// The Dynamic Type size the reading page is drawn at, over the system's.
    ///
    /// Stepping can carry a large system size into the accessibility sizes,
    /// which is right — that is where a reader asking for more ends up — and
    /// it caps at the largest there is.
    func dynamicTypeSize(over system: DynamicTypeSize) -> DynamicTypeSize {
        let all = DynamicTypeSize.allCases
        let index = all.firstIndex(of: system) ?? all.firstIndex(of: .large) ?? 0
        return all[min(index + steps, all.count - 1)]
    }

    /// The size one step away, or nil past either end — for the pinch and
    /// the Mac's ⌘+ and ⌘−, which stop at the ends rather than wrap.
    func stepped(by delta: Int) -> TextSize? {
        let all = TextSize.allCases
        guard let index = all.firstIndex(of: self), all.indices.contains(index + delta)
        else { return nil }
        return all[index + delta]
    }

    /// The next size round the loop, for the footer's one-button cycle.
    var next: TextSize { stepped(by: 1) ?? TextSize.allCases[0] }

    /// The letters on that button — the size it is *at*, not the one it is
    /// going to. A script switch has one other state and naming it is an
    /// instruction; a size has three, and a control that showed the next one
    /// could never tell you where you are.
    ///
    /// Letters rather than `textformat.size`, which was tried: the symbol's
    /// Devanagari cut (`textformat.size.hi`) draws a small क beside a large
    /// one, and at this size the two read as a word rather than as a ramp.
    func shortName(devanagari: Bool) -> String {
        switch self {
        case .medium: devanagari ? "म" : "M"
        case .large: devanagari ? "ब" : "L"
        case .extraLarge: devanagari ? "अ+" : "XL"
        }
    }

    var accessibilityName: String {
        switch self {
        case .medium: "Medium text"
        case .large: "Large text"
        case .extraLarge: "Extra large text"
        }
    }
}

/// The reader's own preferences, persisted in `user.sqlite`.
///
/// Reads are synchronous off an in-memory dictionary; writes go to the database
/// off the main actor. A store that cannot be opened is not fatal — the app runs
/// on defaults and says so in the log, rather than refusing to start.
@Observable
final class Settings {
    var theme: ThemePreference = .system { didSet { persist(theme.rawValue, .theme) } }
    var language: ReadingLanguage = .sanskrit { didSet { persist(language.rawValue, .language) } }
    var textSize: TextSize = .medium { didSet { persist(textSize.rawValue, .textSize) } }

    /// Two pages on a phone on its side, or across an open Duo's crease. Nil
    /// until the reader chooses, and then the device's default stands — see
    /// `ReaderLayout.make`. One choice for both, as the reader sees one
    /// switch.
    var twoPages: Bool? {
        didSet { persist(twoPages.map { $0 ? "1" : "0" } ?? "", .twoPages) }
    }

    /// Whether this screen has shown an iPhone Duo's crease this session, so
    /// Settings can show the switch at the Duo's default rather than at a
    /// phone's. Not stored: it is what the device is, not a choice.
    var hasSeenFold = false

    /// Which blocks the reader draws beneath the shloka.
    ///
    /// Translation and meaning are on out of the box — that is the reading
    /// experience. The word-by-word list is study material and much longer than
    /// the verse itself, so it is opt-in.
    ///
    /// Each is written to `user.sqlite` the moment it changes, so a reader's
    /// choice holds for every future session until they change it again.
    var showTranslation = true { didSet { persist(showTranslation, .showTranslation) } }
    var showMeaning = true { didSet { persist(showMeaning, .showMeaning) } }
    var showWordByWord = false { didSet { persist(showWordByWord, .showWordByWord) } }

    /// A daily notification carrying that day's verse. Off until asked for —
    /// an unsolicited notification is the fastest way to be deleted.
    var dailyReminder = false { didSet { persist(dailyReminder, .dailyReminder) } }
    /// Minutes since midnight, so it stores as one integer rather than a date
    /// whose timezone would have to be interpreted.
    var reminderMinutes = 8 * 60 { didSet { persist(String(reminderMinutes), .reminderMinutes) } }

    /// The reminder time as hour and minute, for the picker and the trigger.
    var reminderTime: DateComponents {
        DateComponents(hour: reminderMinutes / 60, minute: reminderMinutes % 60)
    }

    /// Hide the header and footer while reading, giving the verse the whole
    /// screen. Off by default — controls that vanish have to be asked for.
    var immersiveReading = false { didSet { persist(immersiveReading, .immersiveReading) } }

    /// Show a small share bar under each shloka. On by default: sharing a
    /// verse is the most common thing anyone wants to do with one, and a
    /// feature nobody can find is a feature nobody has.
    var showShareBar = true { didSet { persist(showShareBar, .showShareBar) } }

    /// Whether the welcome has been shown. Written the moment it is dismissed,
    /// so a crash on the first verse cannot resurrect it.
    var hasSeenWelcome = false { didSet { persist(hasSeenWelcome, .hasSeenWelcome) } }

    /// Where the reader last was, so opening the app resumes rather than
    /// restarting. Zero means "never read anything yet".
    var lastVerseID = 0 { didSet { persist(String(lastVerseID), .lastVerseID) } }

    private var store: UserDatabase?
    private var loading = false

    // `nonisolated` because the persist task writes from off the main actor.
    private nonisolated static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Gita",
        category: "Settings"
    )

    private enum Key: String {
        case theme, language, textSize
        case showTranslation, showMeaning, showWordByWord
        case dailyReminder, reminderMinutes
        case lastVerseID, immersiveReading, showShareBar, hasSeenWelcome
        case twoPages
    }

    init(store: UserDatabase? = nil) {
        // `-resetSettings` is handled by `UserDatabase.shared`, which deletes
        // the file before opening it. Deleting it here — after the shared
        // connection was already open — left the app writing to an unlinked
        // file for the rest of the session.

        do {
            self.store = try store ?? UserDatabase()
            load()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-startInEnglish") {
                language = .english
            }
            if ProcessInfo.processInfo.arguments.contains("-twoPages") {
                twoPages = true
            }
            if ProcessInfo.processInfo.arguments.contains("-immersive") {
                immersiveReading = true
            }
            // Off by default, because most readers want the verse and not the
            // grammar — but it is the thing the preview video says the app does,
            // so the tour turns it on rather than the caption overclaiming.
            if ProcessInfo.processInfo.arguments.contains("-showWordByWord") {
                showWordByWord = true
            }
            // A reset is a fresh install as far as the store is concerned, so
            // the welcome would open in front of every UI test in the suite.
            // Tests that want it ask for it.
            if ProcessInfo.processInfo.arguments.contains("-resetSettings") {
                hasSeenWelcome = !ProcessInfo.processInfo.arguments.contains("-showWelcome")
            }
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-forceTheme"),
               index + 1 < arguments.count,
               let forced = ThemePreference(rawValue: arguments[index + 1]) {
                theme = forced
            }
            // The reading size steps up from the system's, so the simulator's
            // own `-UICTContentSizeCategoryOverride` moves it too — but design
            // checks that want one of the app's sizes say so here.
            if let index = arguments.firstIndex(of: "-forceTextSize"),
               index + 1 < arguments.count,
               let forced = TextSize(stored: arguments[index + 1]) {
                textSize = forced
            }
            #endif
        } catch {
            Self.logger.error("No settings store, using defaults: \(error.localizedDescription)")
        }
    }

    private func load() {
        guard let values = try? store?.all() else { return }
        loading = true
        defer { loading = false }

        if let raw = values[Key.theme.rawValue], let value = ThemePreference(rawValue: raw) { theme = value }
        if let raw = values[Key.language.rawValue], let value = ReadingLanguage(rawValue: raw) { language = value }
        if let raw = values[Key.textSize.rawValue], let value = TextSize(stored: raw) { textSize = value }
        twoPages = values[Key.twoPages.rawValue].flatMap { $0.isEmpty ? nil : $0 == "1" }
        showTranslation = values[Key.showTranslation.rawValue].map { $0 == "1" } ?? true
        showMeaning = values[Key.showMeaning.rawValue].map { $0 == "1" } ?? true
        showWordByWord = values[Key.showWordByWord.rawValue].map { $0 == "1" } ?? false
        dailyReminder = values[Key.dailyReminder.rawValue].map { $0 == "1" } ?? false
        reminderMinutes = values[Key.reminderMinutes.rawValue].flatMap(Int.init) ?? 8 * 60
        lastVerseID = values[Key.lastVerseID.rawValue].flatMap(Int.init) ?? 0
        immersiveReading = values[Key.immersiveReading.rawValue].map { $0 == "1" } ?? false
        hasSeenWelcome = values[Key.hasSeenWelcome.rawValue].map { $0 == "1" } ?? false
        showShareBar = values[Key.showShareBar.rawValue].map { $0 == "1" } ?? true
    }

    private func persist(_ value: String, _ key: Key) {
        // `didSet` also fires while loading from disk; writing then would be a
        // pointless round trip back to the value we just read.
        guard !loading, let store else { return }

        // Written now, not on a task — the same defect `Bookmarks.toggle` and
        // `ReadingProgress.record` document at length. iOS suspends the app
        // when it goes to the background and kills it from the switcher without
        // ever scheduling an unstructured task, so the write was lost exactly
        // when it mattered most: `lastVerseID` is set on every page turn, and
        // the one that went missing was always the last verse of the session —
        // reopening the app landed a verse behind where the reader stopped.
        //
        // One small INSERT on the main actor, at most once per setting change.
        do { try store.set(value, for: key.rawValue) }
        catch { Self.logger.error("Could not save \(key.rawValue): \(error.localizedDescription)") }
    }

    private func persist(_ value: Bool, _ key: Key) {
        persist(value ? "1" : "0", key)
    }
}
