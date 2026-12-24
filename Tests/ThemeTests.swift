// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

@MainActor func themeTests() async {
    func light(_ tone: Tone) -> Double {
        let linear = tone.parts.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
    func contrast(_ a: Tone, _ b: Tone) -> Double {
        let pair = [light(a), light(b)].sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }

    /// The background of a window from top to bottom, with its glow and with the northern lights, which are not the same everywhere.
    func windows(_ p: Palette) -> [(height: Double, tone: Tone)] {
        let lights = p.theme.sky == .aurora && !p.opaque ? NorthernLights.lights : []
        return (0...20).flatMap { step -> [(Double, Tone)] in
            let height = Double(step) / 20, place = height * Double(p.window.count - 1), above = min(Int(place), p.window.count - 2)
            var plain = Tone(p.window[above + 1].hex, place - Double(above)).over(p.window[above])
            if let glow = p.glow { plain = Tone(glow.hex, glow.alpha * max(0, 1 - abs(height - Palette.glowMiddle) / Palette.glowReach)).over(plain) }
            return (lights.isEmpty ? [0.5] : Array(stride(from: 0, through: 1, by: 0.1))).map { x in
                (height, lights.reduce(plain) { under, light in
                    let far = hypot((x - light.x) / light.width, (height - light.y) / light.height), fading = NorthernLights.fading
                    guard let next = fading.firstIndex(where: { $0.at > far }) else { return under }
                    let from = fading[next - 1], to = fading[next]
                    return Tone(light.tone.hex, light.tone.alpha * (from.part + (to.part - from.part) * (far - from.at) / (to.at - from.at))).over(under)
                })
            }
        }
    }

    /// What a text may lie on besides the background itself: the forest of "Fairy Tale" with the mist over it.
    func scenery(_ p: Palette) -> [Tone] {
        guard p.theme.sky == .tale else { return [] }
        return FairyTale.surfaces.flatMap { p.opaque ? [$0] : [$0, FairyTale.mist.over($0)] }
    }

    await test("every text: a contrast of 4.5 to 1 at least") {
        for theme in Theme.all {
            for (increased, opaque) in [(false, false), (true, false), (false, true), (true, true)] {
                let p = Palette(theme, increased: increased, opaque: opaque)
                @MainActor func check(_ text: Tone, _ under: Tone, _ what: String, least: Double = 4.5) {
                    let value = contrast(text, under)
                    expect(value >= least, "\(theme.id) \(increased) \(opaque), \(what): \(String(format: "%.2f", value))")
                }
                for (height, window) in windows(p) + scenery(p).map({ (1, $0) }) {
                    for (surface, name) in [(window, "window"), (p.card.over(window), "card")] {
                        for (text, kind) in [(p.text, "text"), (p.secondary, "secondary"), (p.accent, "accent")] {
                            check(text, surface, "\(kind) on the \(name)")
                            // The secondary text on a button means "unavailable".
                            // The accent is only the sign in a tile there: a picture, not a text.
                            if text != p.secondary { check(text, p.button.over(surface), "\(kind) on a button on the \(name)", least: text == p.accent ? 3 : 4.5) }
                        }
                        for (button, state) in [(p.buttonHover, "under the pointer"), (p.buttonPressed, "pressed")] { check(p.text, button.over(surface), "a button \(state) on the \(name)") }
                        check(p.text, p.field.over(surface), "a field")
                        if name == "card" { check(p.small, p.button.over(surface), "the end under a time of the panel") }
                    }
                    let red = p.redCard.over(window)
                    for (text, kind) in [(p.text, "text"), (p.secondary, "secondary")] { check(text, red, "\(kind) on the red card") }
                    for button in [p.button, p.buttonHover, p.buttonPressed] { check(p.text, button.over(red), "a button on the red card") }
                    // The switch of the modes stands in the upper part of the windows.
                    if height < 0.45 {
                        let track = p.track.over(window)
                        check(p.secondary, track, "the switch of the modes")
                        check(p.text, p.trackSelected.over(track), "its chosen half")
                    }
                }
                for window in p.window {
                    let menu = p.sidebar.over(window)
                    check(p.text, menu, "the menu of the settings"); check(p.secondary, menu, "the version in it")
                    for tone in [p.button, p.buttonPressed] { check(p.text, tone.over(menu), "its item under the pointer") }
                }
                check(p.text, p.field.over(p.panel), "an address")
                for tone in [p.buttonHover, p.buttonPressed] {
                    check(p.text, tone.over(p.panel), "a row of the networks")
                }
                check(p.secondary, p.button.over(p.panel), "the coins of a network")
                for text in [p.text, p.secondary, p.accent] {
                    check(text, p.panel, "a panel")
                    if text != p.secondary { check(text, p.button.over(p.panel), "a button on a panel") }
                }
                for tone in p.on { check(p.onText, tone, "what is switched on") }
                for tone in p.start { check(p.onText, tone, "Start") }
                check(p.onRed, p.red, "the red button")
            }
        }
    }
    await test("the colors of the design") {
        equal(Theme.all.map(\.id), ["night", "light", "dark", "aurora", "tale"], "the order in Settings")
        equal(AppIcon.allCases, [.night, .dawn, .graphite, .aurora, .tale], "the icons in the same order")
        let night = Theme.nightOff, aurora = Theme.aurora, light = Theme.light, dark = Theme.dark
        equal(night.window, [Tone(0x0B1030), Tone(0x1B1F5A), Tone(0x3A2A7A)]); equal(night.accent, Tone(0xFFA95F)); equal(night.onText, Tone(0x23103A))
        equal(night.on, [Tone(0xFFB067), Tone(0xF97B3D)]); equal(night.start, [Tone(0xFFB067), Tone(0xF4743A)])
        equal(dark.accent, Tone(0xFFA45C)); equal(dark.on, [Tone(0xFFA863), Tone(0xF4793A)]); equal(dark.start, [Tone(0xFFA863), Tone(0xEE6F33)]); equal(dark.onText, Tone(0x24120A))
        equal(light.window, [Tone(0xF7F5F9), Tone(0xFFF4EA)]); equal(light.text, Tone(0x1D1A22)); equal(light.secondary, Tone(0x65616C)); equal(light.accent, Tone(0xB8480B))
        equal(light.on, [Tone(0xFF9F55), Tone(0xF2742F)]); equal(light.start, light.on); equal(light.onText, Tone(0x2A1206)); equal(light.field, Tone(0xF1EFF5)); equal(light.track, Tone(0xE8E5EE))
        equal(aurora.window, [Tone(0x04101F), Tone(0x062A3A), Tone(0x0B4450)]); equal(aurora.accent, Tone(0x7CF0CB)); equal(aurora.on, [Tone(0x7FF2CC), Tone(0x2FC4BE)]); equal(aurora.start, aurora.on)
        equal(aurora.onText, Tone(0x03201F)); equal(aurora.secondary, Tone(0xC4E6E4)); equal(aurora.trackSelected, Tone(0x1D7C84))
    }
    await test("no yellow is left") {
        for theme in Theme.all {
            for tone in [theme.accent] + theme.on + theme.start + theme.ring {
                let color = tone.native
                let isYellow = color.hueComponent > 0.105 && color.hueComponent < 0.2 && color.saturationComponent > 0.25
                expect(!isYellow, "\(theme.id): \(String(tone.hex, radix: 16))")
            }
        }
    }
    await test("the five icons and the signs are in the app") {
        for icon in AppIcon.allCases { expect(AppImages.icon(icon).size.width > 0, icon.rawValue) }
        for sign in ["bluetooth-off", "telegram", "instagram"] { expect(AppImages.sign(sign).size.width > 0, sign) }
        let symbols = try quoted(after: "systemName: |\\bsymbol\\(|\\bturn\\(").union(SettingsTab.allCases.compactMap(\.symbol)).union(MenuBarSign.allCases.compactMap(\.symbol))
            .union(["checkmark", "doc.on.doc", "checkmark.circle", "exclamationmark.triangle"])
        expect(symbols.count > 25, "\(symbols.count) symbols")
        for symbol in symbols {
            expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, symbol)
        }
    }
    await test("the license is in the app") {
        expect(LicenseView.text.hasPrefix("Copyright © 2026 Karat"))
        expect(LicenseView.text.contains("PolyForm Strict License 1.0.0"))
    }
}
