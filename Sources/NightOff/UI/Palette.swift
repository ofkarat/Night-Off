// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A color as numbers, so that the tests can work out the contrast.
struct Tone: Equatable {
    var hex: UInt32
    var alpha: Double

    init(_ hex: UInt32, _ alpha: Double = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    var parts: [Double] { [Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255] }
    var color: Color { Color(.sRGB, red: parts[0], green: parts[1], blue: parts[2], opacity: alpha) }
    var native: NSColor { NSColor(srgbRed: parts[0], green: parts[1], blue: parts[2], alpha: alpha) }

    /// This tone laid over an opaque one.
    func over(_ base: Tone) -> Tone {
        let mixed = zip(parts, base.parts).map { (own: Double, under: Double) -> UInt32 in
            let part: Double = own * alpha + under * (1 - alpha)
            return UInt32((part * 255).rounded())
        }
        return Tone(mixed[0] << 16 | mixed[1] << 8 | mixed[2])
    }
}

/// The colors of a theme as they are on the screen now. Every text is readable on what lies under it: at least 4.5:1.
struct Palette: Equatable {
    let theme: Theme
    /// "Increase contrast" in the settings of macOS.
    var increased = false
    /// "Reduce transparency" in the settings of macOS.
    var opaque = false

    init(_ theme: Theme, increased: Bool = false, opaque: Bool = false) {
        self.theme = theme
        self.increased = increased
        self.opaque = opaque
    }

    private func surface(_ tone: Tone) -> Tone { opaque ? tone.over(theme.base) : tone }

    var window: [Tone] { theme.window }
    var glow: Tone? { opaque ? nil : theme.glow.map { Tone($0.hex, $0.alpha * (increased ? 0.6 : 1)) } }
    /// The middle of the glow and how far it reaches, as parts of the height of the window.
    static let glowMiddle = 0.6, glowReach = 0.55

    var card: Tone { surface(theme.card) }
    var line: Tone { increased ? theme.strongLine : theme.line }
    var sidebar: Tone { surface(theme.sidebar) }
    var panel: Tone { theme.panel }

    var text: Tone { theme.text }
    var secondary: Tone { increased ? theme.strongSecondary : theme.secondary }
    /// A smaller text on a button.
    var small: Tone { theme.strongSecondary }
    var accent: Tone { theme.accent }

    var on: [Tone] { theme.on }
    var onText: Tone { theme.onText }
    var start: [Tone] { theme.start }
    var field: Tone { surface(theme.field) }
    var button: Tone { surface(theme.button) }
    var buttonHover: Tone { surface(theme.buttonHover) }
    var buttonPressed: Tone { surface(theme.buttonPressed) }
    var track: Tone { surface(theme.track) }
    var trackSelected: Tone { theme.trackSelected }
    var switchOff: Tone { surface(theme.switchOff) }
    /// The one item that nobody should press by accident.
    var red: Tone { Tone(0xD0342C) }
    var onRed: Tone { Tone(0xFFFFFF) }
    var redCard: Tone { surface(Tone(0xD0342C, theme.isDark ? 0.3 : 0.1)) }
    var redLine: Tone { theme.isDark ? Tone(0xFF7F75, increased ? 0.9 : 0.45) : Tone(0xD0342C, increased ? 0.9 : 0.35) }
    var ring: [Tone] { theme.ring }
    var ringTrack: Tone { theme.ringTrack }
}

extension Array where Element == Tone {
    var colors: [Color] { map(\.color) }
    /// From top to bottom.
    var gradient: LinearGradient { LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom) }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette(.nightOff)
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
