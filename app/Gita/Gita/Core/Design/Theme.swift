//
//  Theme.swift
//  Gita
//

import SwiftUI

/// The reading themes.
///
/// Sepia and Vedapuran are real themes, not tints on light/dark mode, so the
/// palette cannot ride on `ColorScheme` alone — it is resolved once and
/// injected through the environment, and every colour in the app is read from
/// it by role.
enum Theme: String, Sendable {
    case light
    case sepia
    case vedapuran
    case dark


    static func resolved(for colorScheme: ColorScheme) -> Theme {
        colorScheme == .dark ? .dark : .light
    }

    // MARK: - Tokens
    //
    // Light and dark are plain: white or black ground, primary/secondary text,
    // and no tint anywhere. Sepia is the only theme that colours anything —
    // choosing System should look like a system app, not like a warm one.

    var background: Color {
        switch self {
        case .light: .white
        case .sepia: Color(hex: 0xF3E9D6)
        case .vedapuran: Color(hex: 0x5B1616)
        case .dark: .black
        }
    }

    var surface: Color {
        switch self {
        case .light: .white
        case .sepia: Color(hex: 0xFBF3E4)
        case .vedapuran: Color(hex: 0x471010)
        case .dark: Color(hex: 0x1C1C1E)
        }
    }

    /// Black on light, white on dark — `.primary` follows the color scheme,
    /// which `preferredColorScheme` has already pinned to match the theme.
    var textPrimary: Color {
        switch self {
        case .light, .dark: .primary
        case .sepia: Color(hex: 0x35291A)
        case .vedapuran: Color(hex: 0xF5E6C4)
        }
    }

    /// Captions, references, counts and glosses.
    ///
    /// Not `.secondary`: the system's secondary label is 3.4:1 on white, under
    /// the 4.5:1 Apple asks for text up to 17pt. Primary at 62% is 6.2:1 on
    /// white and 8:1 on black. Nothing should fade it further — text drawn in
    /// this colour is already as light as it may be.
    var textSecondary: Color {
        switch self {
        case .light, .dark: Color.primary.opacity(0.62)
        case .sepia: Color(hex: 0x6E5C43)
        case .vedapuran: Color(hex: 0xD6BE8E)
        }
    }

    /// Laid over the page while a panel is open beside it — an open Duo, or two
    /// pages on a phone on its side — so the page reads as behind the panel.
    /// Sepia's own ink rather than black, so the warm page darkens and does
    /// not grey.
    var scrim: Color {
        switch self {
        case .light: Color.black.opacity(0.22)
        case .sepia: Color(hex: 0x35291A).opacity(0.28)
        case .vedapuran: Color(hex: 0x260707).opacity(0.55)
        case .dark: Color.black.opacity(0.55)
        }
    }

    /// The colour of controls. Monochrome outside Sepia and Vedapuran: a
    /// "System" theme that tinted everything saffron was the whole problem.
    var accent: Color {
        switch self {
        case .light, .dark: .primary
        case .sepia: Color(hex: 0xB4571A)
        case .vedapuran: Color(hex: 0xF2CB6E)
        }
    }

    /// The colour of a thing that is on, or that you are in: a switch turned
    /// on, the chapter and the verse the reader is currently at.
    ///
    /// The one place brand colour is allowed past the rail. `accent` is
    /// deliberately monochrome outside Sepia — a "System" theme that tinted
    /// every control saffron was the original mistake — but *state* is not a
    /// control, and a black disc marking where you are reads as a hole in the
    /// page rather than as a place.
    ///
    /// The yellow end of the ramp in Light; the deep orange at its foot in
    /// Dark, where that yellow glares against black. Sepia keeps its own
    /// accent: it is the one theme that already colours its controls, and a
    /// second colour beside that reads as a mistake.
    var selectionTint: Color {
        switch self {
        case .light: Brand.ramp[0]
        case .dark: Brand.ramp[3]
        case .sepia, .vedapuran: accent
        }
    }

    /// `selectionTint` with a sheen, for the one selected thing on a panel.
    ///
    /// Built *around* each theme's own tint rather than from the whole ramp,
    /// so `onSelection` stays the right ink. Sweeping yellow to vermillion in
    /// every theme would look like the brand but break that pairing: dark ink
    /// is correct on Light's yellow and invisible on the vermillion the same
    /// sweep would end in.
    ///
    /// Sepia keeps a single hue and shifts only in weight. It is the one theme
    /// that already colours its controls, and a second colour beside that reads
    /// as a mistake, which is the rule `selectionTint` above follows too.
    var selectionGradient: LinearGradient {
        let stops: [Color] = switch self {
        case .light: [Brand.ramp[0], Brand.ramp[1]]
        case .dark:  [Brand.ramp[2], Brand.ramp[3]]
        case .sepia: [accent, accent.opacity(0.78)]
        case .vedapuran: [Color(hex: 0xF5D47A), Color(hex: 0xC98C28)]
        }
        return LinearGradient(colors: stops, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// The switch track, which is the same idea with a different constraint.
    ///
    /// A track carries no text, only a white knob, so it is free to sweep the
    /// ramp properly where `selectionGradient` cannot: yellow into orange in
    /// Light, and the same sweep reversed in Dark, so the deep end meets the
    /// eye first against a dark ground. Sepia shifts weight rather than hue,
    /// for the reason given above.
    ///
    /// Two gradients rather than one because the constraints genuinely differ.
    /// Reversing this one under a numeral would end Dark's sweep in yellow,
    /// and `onSelection` there is white.
    var switchGradient: LinearGradient {
        let stops: [Color] = switch self {
        case .light: [Brand.ramp[0], Brand.ramp[2]]
        case .dark:  [Brand.ramp[2], Brand.ramp[0]]
        case .sepia: [accent.opacity(0.78), accent]
        case .vedapuran: [Color(hex: 0xC98C28), Color(hex: 0xF5D47A)]
        }
        return LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing)
    }

    /// The ink to draw *on* `selectionTint`.
    ///
    /// Not `background`, which is what a monochrome accent wanted: white on the
    /// ramp's yellow is barely there. Dark on the yellow, white on the deep
    /// orange, and Sepia unchanged.
    var onSelection: Color {
        switch self {
        case .light: Color(hex: 0x3A2306)
        case .dark: .white
        case .sepia: background
        case .vedapuran: Color(hex: 0x3A1504)
        }
    }

    var divider: Color {
        switch self {
        case .light, .dark: Color.secondary.opacity(0.25)
        case .sepia: Color(hex: 0x35291A).opacity(0.15)
        case .vedapuran: Color(hex: 0xE0B04A).opacity(0.24)
        }
    }

    /// Ink for the main shloka lines — luminous gold in Vedapuran, primary ink
    /// everywhere else.
    var shlokaInk: Color {
        self == .vedapuran ? Color(hex: 0xF7D884) : textPrimary
    }

    /// Whether the main shloka sits inside the illuminated golden manuscript
    /// sanctuary card. True exclusively for Vedapuran; Light, Sepia and Dark
    /// stay plain.
    var hasShlokaSanctuary: Bool {
        self == .vedapuran
    }

    var sanctuaryBackground: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0x481010), Color(hex: 0x380B0B)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var sanctuaryBorder: Color {
        Color(hex: 0xE0B04A).opacity(0.65)
    }

    var sanctuaryOrnament: Color {
        Color(hex: 0xF2CB6E)
    }

    var sanctuaryShadow: Color {
        Color(hex: 0x180303).opacity(0.50)
    }

    /// What to call it on screen. `ThemePreference` names the *choice*,
    /// including "System"; this names the palette that choice resolved to.
    func displayName(isDevanagari: Bool) -> String {
        switch self {
        case .light: isDevanagari ? "प्रकाश" : "Light"
        case .sepia: isDevanagari ? "सेपिया" : "Sepia"
        case .vedapuran: isDevanagari ? "वेद पुराण" : "Vedapuran"
        case .dark: isDevanagari ? "अंधकार" : "Dark"
        }
    }

    var colorScheme: ColorScheme {
        self == .dark || self == .vedapuran ? .dark : .light
    }
}

extension EnvironmentValues {
    @Entry var theme: Theme = .light
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// The two tints progress is drawn with, in the app and in the widget alike.
///
/// Here rather than in the widget's own file, which is where they began: this
/// file is compiled into both targets, so putting them anywhere else only made
/// them harder to find from the half that also needs them.
extension Theme {
    /// The unfilled part of a ring. A tint of the ramp's own yellow rather than
    /// grey: a cold grey track beside a saffron arc reads as two designs, and
    /// what is left to read should look like the same book.
    var track: Color {
        Brand.ramp[0].opacity(colorScheme == .dark ? 0.22 : 0.28)
    }

    /// A breath of saffron in the corner, so a surface reads as this app's
    /// rather than as a system panel. Kept under 12% — behind text, at widget
    /// size, anything stronger is a stain rather than a light.
    var wash: RadialGradient {
        RadialGradient(
            colors: [Brand.ramp[0].opacity(colorScheme == .dark ? 0.16 : 0.11), .clear],
            center: .topTrailing,
            startRadius: 0,
            endRadius: 190
        )
    }
}
