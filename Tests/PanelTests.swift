// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

@MainActor func panelTests() async {
    let name = "com.ab.nightoff.tests.panel.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }

    let settings = Settings(defaults: defaults), open = ActionLimits(problems: [:])
    let clock = FakeClock()
    func timer(_ kind: SleepTimer.Kind = .user, _ seconds: TimeInterval? = nil) -> SleepTimer {
        let timer = SleepTimer(kind: kind, store: nil, ticksByItself: false)
        if let seconds { timer.start(end: Date().addingTimeInterval(seconds), isExact: false) }
        return timer
    }

    await test("the ready-made layouts") {
        var panel = PanelLayout()
        equal(panel.scheme, .usual); equal(panel.shown, [.sleepIn, .ownTime, .caffeine])
        panel.choose(.quick)
        equal(panel.shown, [.sleepIn, .caffeine]); equal(panel.scheme, .quick)
        panel.choose(.full)
        equal(panel.shown, [.sleepIn, .ownTime, .atTime, .caffeine, .caffeineFor, .actions, .now]); equal(panel.scheme, .full)
    }
    await test("a change by hand: no ready-made layout is lit up, until it is equal to one again") {
        var panel = PanelLayout()
        panel.set(.actions, true)
        expect(panel.scheme == nil)
        panel.set(.actions, false)
        equal(panel.scheme, .usual)
        panel.move(from: 0, to: 3)
        expect(panel.scheme == nil); equal(panel.shown, [.ownTime, .caffeine, .sleepIn])
        panel.choose(.usual)
        equal(panel.order, PanelBlock.allCases)
        panel.setTimes([60], for: .sleepIn)
        panel.hasHeader = false; panel.showsEnds = false; panel.theme = "tale"
        equal(panel.scheme, .usual, "the times and the look are the user's own in every layout")
        panel.move(from: 9, to: 0); panel.move(from: 0, to: -1)
        equal(panel.scheme, .usual)
    }
    await test("the last block cannot be turned off") {
        var panel = PanelLayout()
        for block in PanelBlock.allCases { panel.set(block, false) }
        equal(panel.shown, [.caffeine], "the last one that was on"); expect(!panel.canTurnOff(.caffeine)); expect(panel.canTurnOff(.actions))
    }
    await test("one to six buttons with a time") {
        var panel = PanelLayout()
        equal(panel.times(.sleepIn), [900, 1800, 3600]); equal(panel.times(.caffeineFor), [3600, 7200, 14_400])
        panel.setTimes([1200, 0, 1200, 21_600, 5], for: .sleepIn)
        equal(panel.times(.sleepIn), [1200, 21_600, 5])
        panel.setTimes([], for: .sleepIn); panel.setTimes([0], for: .sleepIn)
        equal(panel.times(.sleepIn), [1200, 21_600, 5], "one at least")
        panel.setTimes([1, 2, 3, 4, 5, 6, 7], for: .sleepIn)
        equal(panel.times(.sleepIn), [1, 2, 3, 4, 5, 6], "six at most")
        panel.setTimes([60], for: .caffeine)
        equal(panel.times(.caffeine), [])
    }
    await test("the panel is remembered, broken lists do no harm") {
        let s = Settings(defaults: defaults)
        s.panel.choose(.full); s.panel.move(from: 4, to: 0); s.panel.set(.ownTime, false); s.panel.setTimes([600], for: .caffeineFor)
        s.panel.hasHeader = false; s.panel.showsEnds = false; s.panel.theme = "aurora"
        equal(Settings(defaults: defaults).panel, s.panel)
        for broken in [nil, "x", ["on": [String]()], ["on": ["dance"]], ["order": 5]] as [Any?] { equal(PanelLayout(stored: broken), PanelLayout()) }
        let odd = PanelLayout(stored: ["order": ["caffeine", "dance", "caffeine", "actions"], "on": ["actions"], "sleepIn": [0], "caffeineFor": [1, 2, 3, 4]])
        equal(odd.order, [.caffeine, .actions, .sleepIn, .ownTime, .atTime, .caffeineFor, .now]); equal(odd.shown, [.actions])
        equal(odd.times(.sleepIn), [900, 1800, 3600]); equal(odd.times(.caffeineFor), [1, 2, 3, 4])
    }
    await test("a panel of version 2.2: the new blocks take their places and stay off, the look is the usual one") {
        let old = PanelLayout(stored: ["order": ["sleepIn", "ownTime", "caffeine", "caffeineFor", "actions"], "on": ["sleepIn", "ownTime", "caffeine"], "sleepIn": [600], "caffeineFor": [1800]])
        equal(old.order, PanelBlock.allCases); equal(old.scheme, .usual); equal(old.times(.sleepIn), [600])
        expect(old.hasHeader && old.showsEnds && old.theme == nil)
    }
    await test("the panel has the theme of the windows until it is given one of its own") {
        settings.theme = .dark
        equal(settings.panelTheme, .dark)
        settings.panel.theme = "tale"
        equal(settings.panelTheme, .tale); equal(settings.shownTheme, .dark)
        settings.panel.theme = "gone"
        equal(settings.panelTheme, .dark, "a theme this version does not have")
        settings.panel.theme = nil
        settings.theme = .nightOff
    }
    await test("the time next to the sign: words, digits or nothing") {
        defer { settings.language = .system }
        settings.language = .en
        equal(MenuBarTime.words.text(5040).replacingOccurrences(of: "\u{a0}", with: " "), "1 hr 24 min"); equal(MenuBarTime.digits.text(5040), "1:24"); equal(MenuBarTime.none.text(5040), "")
        equal(MenuBarTime.words.text(45), "00:45"); equal(MenuBarTime.digits.text(45), "00:45")
        equal(MenuBarTime.digits.text(45, bySeconds: false), "1"); equal(MenuBarTime.words.text(45, bySeconds: false), Fmt.duration(60), "Caffeine is not counted by seconds")
        for sign in MenuBarSign.allCases { let image = AppImages.menuBar(sign); expect(image.isTemplate && image.size.height > 5 && image.size.height < 22, "\(sign.rawValue) \(image.size)") }
    }
    await test("the menu bar: a sign with the time, and nothing when it is switched off") {
        let caffeine = Caffeine(settings: settings, lock: TrialWakeLock(), clock: { clock.sample }, endsByItself: false), sleep = timer()
        let controller = StatusItemController(timer: sleep, battery: timer(.battery), caffeine: caffeine, settings: settings,
                                              panel: PanelController { fatalError() }, openWindow: {}, openSettings: {})
        settings.showsInMenuBar = false
        controller.update()
        expect(controller.item == nil)
        settings.showsInMenuBar = true
        settings.menuBarTime = .digits
        controller.redraw()
        expect(controller.item?.button?.image != nil); equal(controller.item?.button?.title ?? "-", "")
        sleep.start(end: Date().addingTimeInterval(5040), isExact: false)
        controller.update()
        equal(controller.item?.button?.title ?? "-", " 1:24")
        settings.menuBarTime = .none
        controller.redraw()
        equal(controller.item?.button?.title ?? "-", "")
        sleep.cancel()
        settings.showsInMenuBar = false
        controller.redraw()
        expect(controller.item == nil, "gone at once")
        settings.showsInMenuBar = true
        settings.menuBarTime = .words
    }
    await test("it stands under the moon and never beyond the edge of the screen") {
        let first = CGRect(x: 0, y: 0, width: 1512, height: 944), second = CGRect(x: -1920, y: 200, width: 1920, height: 1055)
        for screen in [first, second] {
            for x in stride(from: screen.minX, through: screen.maxX - 24, by: 97) {
                for height in [180.0, 420, 640] {
                    let sign = CGRect(x: x, y: screen.maxY, width: 24, height: 38)
                    let frame = PanelPlace.frame(CGSize(width: PanelView.width, height: height), under: sign, on: screen)
                    expect(screen.contains(frame), "\(sign) \(frame)"); equal(frame.size, CGSize(width: PanelView.width, height: height))
                    equal(frame.maxY, screen.maxY - PanelPlace.gap)
                }
            }
        }
        // Whatever the height of the panel is, the window around it stays the same and shows it as a whole.
        let sign = CGRect(x: 700, y: 944, width: 24, height: 38)
        let faces = [180.0, 420, 640].map { PanelPlace.frame(CGSize(width: PanelView.width, height: $0), under: sign, on: first) }
        let windows = faces.map { PanelPlace.window(around: $0, on: first) }
        for (window, face) in zip(windows, faces) { equal(window, windows[0]); expect(window.contains(face)); equal(window.midX, face.midX) }
        let middle = PanelPlace.frame(CGSize(width: 316, height: 300), under: CGRect(x: 700, y: 944, width: 24, height: 38), on: first)
        equal(middle.midX, 712)
    }

    await test("the panel has one width and fits on a small screen in all 40 languages") {
        defer { settings.language = .system }
        settings.panel.choose(.full)
        let caffeine = Caffeine(settings: settings, lock: TrialWakeLock(), clock: { clock.sample }, endsByItself: false)
        for language in AppLanguage.all {
            settings.language = language
            for state in ["usual", "timer", "battery", "caffeine"] {
                if state == "caffeine" { caffeine.start(seconds: 0) } else { caffeine.stop() }
                let view = LivePanel(timer: timer(.user, state == "timer" ? 40_000 : nil), battery: timer(.battery, state == "battery" ? 60 : nil), caffeine: caffeine,
                                     settings: settings, limits: open, commands: PanelCommands())
                let size = NSHostingView(rootView: view).fittingSize
                equal(size.width, PanelView.width, "\(language.rawValue), \(state)")
                expect(size.height < 720, "\(language.rawValue), \(state): \(size.height)")
            }
        }
    }
    await test("Caffeine is turned on and nothing changes its place") {
        for scheme in PanelLayout.Scheme.allCases {
            var panel = PanelLayout()
            panel.choose(scheme)
            equal(panel.shown(isAwake: true), panel.shown); equal(panel.shown(isAwake: false), panel.shown)
            panel.move(from: 0, to: 6)
            equal(panel.shown(isAwake: true), panel.shown, "in an order of the user's own")
        }
        // A panel without its block: it has to be turned off somewhere.
        var panel = PanelLayout()
        panel.set(.caffeine, false)
        equal(panel.shown(isAwake: false), [.sleepIn, .ownTime]); equal(panel.shown(isAwake: true), [.sleepIn, .ownTime, .caffeine])
        panel.set(.caffeineFor, true); panel.set(.now, true)
        equal(panel.shown(isAwake: true), [.sleepIn, .ownTime, .caffeineFor, .caffeine, .now])
    }
    await test("the panel knows how much higher it will be with Caffeine on") {
        defer { settings.language = .system; settings.panel = PanelLayout() }
        for language in [AppLanguage.en, .ru, .ar, .th] {
            settings.language = language
            for (scheme, hasBlock) in [(PanelLayout.Scheme.usual, true), (.full, true), (.usual, false), (.full, false)] {
                settings.panel.choose(scheme); settings.panel.set(.caffeine, hasBlock)
                let sleeping = PanelView(settings: settings, limits: open), heights = [nil, Date().addingTimeInterval(3600)].map { end in
                    NSHostingView(rootView: PanelView(settings: settings, limits: open, session: .init(start: Date(), end: end))).fittingSize.height
                }
                equal(heights[0], heights[1], "with a limit and without one")
                equal(NSHostingView(rootView: sleeping).fittingSize.height + sleeping.reserve, heights[0], "\(language.rawValue), \(scheme), \(hasBlock)")
            }
        }
    }
    await test("the open panel follows Caffeine and the timer") {
        settings.panel.choose(.usual)
        let caffeine = Caffeine(settings: settings, lock: TrialWakeLock(), clock: { clock.sample }, endsByItself: false), sleep = timer()
        @MainActor func live() -> LivePanel {
            LivePanel(timer: sleep, battery: timer(.battery), caffeine: caffeine, settings: settings, limits: open, commands: PanelCommands())
        }
        let panel = NSHostingView(rootView: live())
        @MainActor func height() async throws -> CGFloat {
            try await Task.sleep(nanoseconds: 50_000_000)
            panel.layoutSubtreeIfNeeded()
            return panel.fittingSize.height
        }
        let usual = try await height()
        for change in [{ caffeine.start(seconds: 3600) }, { caffeine.stop() }, { sleep.start(end: Date().addingTimeInterval(3600), isExact: false) }, { sleep.cancel() }] {
            change()
            equal(try await height(), NSHostingView(rootView: live()).fittingSize.height)
        }
        caffeine.start(seconds: 3600)
        expect(try await height() > usual, "with \"Extend\"")
    }
}
