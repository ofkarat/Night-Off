// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A theme of the app. A new one is described below and added to the list: nothing else has to be changed.
struct Theme: Identifiable, Equatable {
    enum Sky { case plain, stars, aurora, tale }

    /// The name in the settings of the app.
    let id: String
    let name: () -> String
    let isDark: Bool

    // Surfaces. "window", "on", "start" and "ring" go from top to bottom.
    let window: [Tone]
    let sky: Sky
    var glow: Tone?
    /// What the translucent surfaces turn into a plain color with when macOS is asked to reduce transparency.
    let base: Tone
    let card: Tone
    let line: Tone
    let strongLine: Tone
    let sidebar: Tone
    /// Sheets, the calendar, the plate before sleep.
    let panel: Tone

    let text: Tone
    let secondary: Tone
    let strongSecondary: Tone
    let accent: Tone

    /// What is switched on or chosen, and what is written on it.
    let on: [Tone]
    let start: [Tone]
    let onText: Tone
    let field: Tone
    let button: Tone
    let buttonHover: Tone
    let buttonPressed: Tone
    let track: Tone
    let trackSelected: Tone
    let switchOff: Tone
    let ring: [Tone]
    let ringTrack: Tone

    /// In the order of the icons they go with.
    static let all: [Theme] = [.nightOff, .light, .dark, .aurora, .tale]
    static func named(_ id: String?) -> Theme? { all.first { $0.id == id } }
    static func == (one: Theme, other: Theme) -> Bool { one.id == other.id }

    static let nightOff = Theme(
        id: "night", name: { "Night Off" }, isDark: true,
        window: [Tone(0x0B1030), Tone(0x1B1F5A), Tone(0x3A2A7A)], sky: .stars, glow: Tone(0xFF8C3C, 0.17), base: Tone(0x141955),
        card: Tone(0xFFFFFF, 0.075), line: Tone(0xFFFFFF, 0.13), strongLine: Tone(0xFFFFFF, 0.6), sidebar: Tone(0xFFFFFF, 0.035), panel: Tone(0x1B1F55),
        text: Tone(0xFFFFFF), secondary: Tone(0xCFCBEF), strongSecondary: Tone(0xEDEBFC), accent: Tone(0xFFA95F),
        on: [Tone(0xFFB067), Tone(0xF97B3D)], start: [Tone(0xFFB067), Tone(0xF4743A)], onText: Tone(0x23103A),
        field: Tone(0x080A28, 0.42), button: Tone(0xFFFFFF, 0.1), buttonHover: Tone(0xFFFFFF, 0.14), buttonPressed: Tone(0xFFFFFF, 0.05),
        track: Tone(0xFFFFFF, 0.075), trackSelected: Tone(0x6256C8), switchOff: Tone(0xFFFFFF, 0.16),
        ring: [Tone(0xFFC48A), Tone(0xFF9F58), Tone(0xF4743A)], ringTrack: Tone(0xFFFFFF, 0.1))

    static let light = Theme(
        id: "light", name: { L("Light") }, isDark: false,
        window: [Tone(0xF7F5F9), Tone(0xFFF4EA)], sky: .plain, base: Tone(0xFFFFFF),
        card: Tone(0xFFFFFF), line: Tone(0x000000, 0.08), strongLine: Tone(0x000000, 0.5), sidebar: Tone(0x000000, 0.025), panel: Tone(0xFFFFFF),
        text: Tone(0x1D1A22), secondary: Tone(0x65616C), strongSecondary: Tone(0x3C3943), accent: Tone(0xB8480B),
        on: [Tone(0xFF9F55), Tone(0xF2742F)], start: [Tone(0xFF9F55), Tone(0xF2742F)], onText: Tone(0x2A1206),
        field: Tone(0xF1EFF5), button: Tone(0xF1EFF5), buttonHover: Tone(0xE8E5EE), buttonPressed: Tone(0xDDD9E5),
        track: Tone(0xE8E5EE), trackSelected: Tone(0xFFFFFF), switchOff: Tone(0xD6D2DE),
        ring: [Tone(0xFFB676), Tone(0xFF9F55), Tone(0xF2742F)], ringTrack: Tone(0x000000, 0.08))

    static let dark = Theme(
        id: "dark", name: { L("Dark") }, isDark: true,
        window: [Tone(0x1C1C1E), Tone(0x1C1C1E)], sky: .plain, base: Tone(0x1C1C1E),
        card: Tone(0x2A2A2D), line: Tone(0xFFFFFF, 0.09), strongLine: Tone(0xFFFFFF, 0.55), sidebar: Tone(0xFFFFFF, 0.03), panel: Tone(0x2A2A2D),
        text: Tone(0xF5F5F7), secondary: Tone(0xA6A6AD), strongSecondary: Tone(0xD4D4DA), accent: Tone(0xFFA45C),
        on: [Tone(0xFFA863), Tone(0xF4793A)], start: [Tone(0xFFA863), Tone(0xEE6F33)], onText: Tone(0x24120A),
        field: Tone(0x3A3A3E), button: Tone(0x3A3A3E), buttonHover: Tone(0x434348), buttonPressed: Tone(0x303034),
        track: Tone(0x2F2F33), trackSelected: Tone(0x5A5A60), switchOff: Tone(0x4A4A50),
        ring: [Tone(0xFFC48A), Tone(0xFF9C54), Tone(0xEE6F33)], ringTrack: Tone(0xFFFFFF, 0.1))

    static let aurora = Theme(
        id: "aurora", name: { L("Aurora") }, isDark: true,
        window: [Tone(0x04101F), Tone(0x062A3A), Tone(0x0B4450)], sky: .aurora, base: Tone(0x07303F),
        card: Tone(0xFFFFFF, 0.085), line: Tone(0xFFFFFF, 0.15), strongLine: Tone(0xFFFFFF, 0.6), sidebar: Tone(0xFFFFFF, 0.03), panel: Tone(0x0A3340),
        text: Tone(0xFFFFFF), secondary: Tone(0xC4E6E4), strongSecondary: Tone(0xE6F7F6), accent: Tone(0x7CF0CB),
        on: [Tone(0x7FF2CC), Tone(0x2FC4BE)], start: [Tone(0x7FF2CC), Tone(0x2FC4BE)], onText: Tone(0x03201F),
        field: Tone(0x020D18, 0.45), button: Tone(0xFFFFFF, 0.1), buttonHover: Tone(0xFFFFFF, 0.14), buttonPressed: Tone(0xFFFFFF, 0.05),
        track: Tone(0xFFFFFF, 0.1), trackSelected: Tone(0x1D7C84), switchOff: Tone(0xFFFFFF, 0.16),
        ring: [Tone(0xA6F7DE), Tone(0x5FE0C6), Tone(0x2FC4BE)], ringTrack: Tone(0xFFFFFF, 0.1))

    static let tale = Theme(
        id: "tale", name: { L("Fairy Tale") }, isDark: true,
        window: [Tone(0x170B36), Tone(0x3A165E), Tone(0x672974)], sky: .tale, glow: Tone(0xFF9BE6, 0.13), base: Tone(0x3B175C),
        card: Tone(0xFFFFFF, 0.08), line: Tone(0xFFFFFF, 0.15), strongLine: Tone(0xFFFFFF, 0.6), sidebar: Tone(0xFFFFFF, 0.035), panel: Tone(0x3A1759),
        text: Tone(0xFFFFFF), secondary: Tone(0xEBD6F6), strongSecondary: Tone(0xF9EEFD), accent: Tone(0xFFB9EE),
        on: [Tone(0xFFC6F1), Tone(0xE48CE2)], start: [Tone(0xFFC6F1), Tone(0xDB7FE4)], onText: Tone(0x2C0A40),
        field: Tone(0x12062B, 0.45), button: Tone(0xFFFFFF, 0.1), buttonHover: Tone(0xFFFFFF, 0.14), buttonPressed: Tone(0xFFFFFF, 0.05),
        track: Tone(0xFFFFFF, 0.09), trackSelected: Tone(0x8A3FA8), switchOff: Tone(0xFFFFFF, 0.16),
        ring: [Tone(0xFFE0F7), Tone(0xFFB9EE), Tone(0xDB7FE4)], ringTrack: Tone(0xFFFFFF, 0.1))
}
