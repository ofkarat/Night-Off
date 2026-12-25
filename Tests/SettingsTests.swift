// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func settingsTests() async {
    let name = "com.ab.nightoff.tests.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }

    await test("out of the box") {
        let s = Settings(defaults: defaults)
        equal(s.theme, .nightOff); expect(!s.followsSystem); equal(s.dayTheme, .light); equal(s.nightTheme, .dark)
        equal(s.language, .system); equal(s.icon, .night); equal(s.warning, 60)
        equal(s.actions, .standard); equal(s.actions.order, [.sleep, .lock, .pause, .mute, .wifi, .bluetooth, .quitApps]); equal(s.selection, [.sleep, .lock, .pause])
        expect(s.restoresAfterWake); expect(!s.sleepsOnLowBattery); equal(s.lowBatteryLevel, 20)
        equal(s.buttons, [300, 900, 1800, 3600, 7200, 10_800], "minutes in the first row, hours in the second")
        equal(s.caffeineButtons, [1800, 3600, 7200, 14_400, 28_800, 0], "\"No limit\" comes last"); equal(s.caffeineTime, 0, "and is the one that is chosen")
        expect(s.keepsDisplayOn && !s.staysAwakeShut)
        equal(s.panel, PanelLayout()); equal(s.ownTime, 2700); equal(s.ownClock, 23 * 60)
        expect(s.showsInMenuBar && s.showsCaffeineTime); equal(s.menuBarSign, .logo); equal(s.menuBarTime, .words)
        equal(s.quitRule, QuitRule()); equal(s.closing, .dock)
        expect(s.clock.isLive && s.target(now: Date()) == nil, "nothing to start yet")
    }
    await test("every choice is remembered") {
        let s = Settings(defaults: defaults)
        s.ownTime = 5400; s.warning = 0; s.language = .es419; s.theme = .aurora; s.icon = .aurora
        s.followsSystem = true; s.dayTheme = .nightOff; s.nightTheme = .aurora
        s.setDefault(.lock, false); s.setDefault(.wifi, true); s.restoresAfterWake = false; s.sleepsOnLowBattery = true; s.lowBatteryLevel = 25
        s.lowBatteryHasWorked = true
        s.setButtons([60, 5]); s.setCaffeineButtons([600, 60]); s.caffeineTime = 60; s.keepsDisplayOn = false; s.staysAwakeShut = true
        s.panel.choose(.quick); s.panel.setTimes([1200], for: .sleepIn); s.ownClock = 95
        s.showsInMenuBar = false; s.menuBarSign = .zzz; s.menuBarTime = .digits; s.showsCaffeineTime = false; s.closing = .quit
        s.quitRule.choose(ChosenApp(id: "com.apple.Safari", name: "Safari"), true)
        let again = Settings(defaults: defaults)
        equal(again.ownTime, 5400); equal(again.warning, 0); equal(again.language, .es419)
        equal(again.theme, .aurora); equal(again.icon, .aurora); equal(again.selection, [.sleep, .pause, .wifi])
        expect(again.followsSystem); equal(again.dayTheme, .nightOff); equal(again.nightTheme, .aurora)
        expect(!again.restoresAfterWake); expect(again.sleepsOnLowBattery); equal(again.lowBatteryLevel, 25); expect(again.lowBatteryHasWorked)
        equal(again.buttons, [60, 5]); equal(again.caffeineButtons, [600, 60, 0]); equal(again.caffeineTime, 60)
        expect(!again.keepsDisplayOn && again.staysAwakeShut)
        equal(again.panel, s.panel); equal(again.ownClock, 95)
        expect(!again.showsInMenuBar && !again.showsCaffeineTime); equal(again.closing, .quit); equal(again.menuBarSign, .zzz); equal(again.menuBarTime, .digits)
        equal(again.quitRule, s.quitRule)
        defaults.removePersistentDomain(forName: name)
    }
    /// Everything that can be chosen, one line for each published property.
    @MainActor func choices(_ s: Settings) -> [Choice] {
        let looks: [any Equatable] = [s.language, s.icon, s.warning, s.theme.id, s.followsSystem, s.dayTheme.id, s.nightTheme.id]
        let actions: [any Equatable] = [s.actions, s.chosen, s.quitRule, s.restoresAfterWake, s.sleepsOnLowBattery, s.lowBatteryLevel]
        let times: [any Equatable] = [s.clock.isLive, s.buttons, s.caffeineButtons, s.caffeineTime, s.keepsDisplayOn, s.staysAwakeShut]
        let bar: [any Equatable] = [s.showsInMenuBar, s.menuBarSign, s.menuBarTime, s.showsCaffeineTime, s.panel, s.ownTime, s.ownClock, s.closing]
        return (looks + actions + times + bar).map(Choice.init)
    }
    @MainActor func changeAll(_ s: Settings) {
        s.language = .de; s.icon = .tale; s.warning = 300; s.theme = .tale; s.followsSystem = true; s.dayTheme = .aurora; s.nightTheme = .tale
        s.setDefault(.lock, false); s.setDefault(.mute, true); s.quitRule.mode = .only; s.restoresAfterWake = false; s.sleepsOnLowBattery = true; s.lowBatteryLevel = 45
        s.clock.add(900, now: Date(), calendar: .current); s.setButtons([60]); s.setCaffeineButtons([600]); s.caffeineTime = 600; s.keepsDisplayOn = false; s.staysAwakeShut = true
        s.showsInMenuBar = false; s.menuBarSign = .bed; s.menuBarTime = .digits; s.showsCaffeineTime = false; s.panel.choose(.quick); s.ownTime = 600; s.ownClock = 5; s.closing = .quit
        s.hasSaidWhereItIs = true
    }
    await test("reset: every choice is as on the first day") {
        defer { defaults.removePersistentDomain(forName: name) }
        let fresh = Settings(defaults: defaults), usual = choices(fresh)
        // The look of macOS is no choice; everything else is in the list.
        equal(Mirror(reflecting: fresh).children.filter { $0.label?.hasPrefix("_") == true }.count, usual.count + 1)
        let s = Settings(defaults: defaults), updates = UpdateController(defaults: defaults, source: UpdateSource(), installer: nil)
        changeAll(s)
        updates.isAutomatic = false
        s.isWindowOpen = false; s.lowBatteryHasWorked = true
        defaults.set("{{1, 2}, {3, 4}}", forKey: "mainWindow")
        let changed = choices(s)
        for (one, other) in zip(changed, usual) { expect(one != other, "not changed by the test: \(one)") }

        FactoryReset.run(s, updates, defaults: defaults)
        equal(choices(s), usual); expect(updates.isAutomatic && !s.hasSaidWhereItIs)
        equal(Loc.code, Loc.resolve(.system), "the language too")
        for key in Settings.keys + ["mainWindow", "settingsWindow"] { expect(defaults.object(forKey: key) == nil, "\(key) is still saved") }
        equal(choices(Settings(defaults: defaults)), usual, "after the next launch as well")
        expect(!s.isWindowOpen && s.lowBatteryHasWorked, "what has happened is not a choice")
    }
    await test("reset: there is something to do only after a change, a theme or an icon is none") {
        defer { defaults.removePersistentDomain(forName: name) }
        let updates = UpdateController(defaults: defaults, source: UpdateSource(), installer: nil)
        @MainActor func isNeeded(_ s: Settings) -> Bool { FactoryReset.isNeeded(s, updates, opensAtLogin: false) }
        let taste: [@MainActor (Settings) -> Void] = [
            { $0.icon = .tale }, { $0.theme = .tale }, { $0.followsSystem = true }, { $0.dayTheme = .aurora }, { $0.nightTheme = .tale }, { $0.menuBarSign = .bed },
            { $0.panel.theme = "tale" }, { $0.clock.add(900, now: Date(), calendar: .current) }, { $0.choose([.mute]) }, { $0.caffeineTime = 7200 }, { $0.ownTime = 600 }, { $0.ownClock = 5 }]
        let changes: [@MainActor (Settings) -> Void] = [
            { $0.language = .de }, { $0.warning = 300 }, { $0.setDefault(.lock, false) }, { $0.quitRule.mode = .only }, { $0.restoresAfterWake = false },
            { $0.sleepsOnLowBattery = true }, { $0.lowBatteryLevel = 45 }, { $0.setButtons([60]) }, { $0.setCaffeineButtons([600]) }, { $0.keepsDisplayOn = false },
            { $0.staysAwakeShut = true }, { $0.showsInMenuBar = false }, { $0.menuBarTime = .digits }, { $0.showsCaffeineTime = false }, { $0.panel.choose(.quick) }, { $0.closing = .quit }]
        let s = Settings(defaults: defaults), usual = choices(s)
        // The theme of the menu belongs to its layout: one line in the list, a change and not a change here.
        equal(taste.count + changes.count, usual.count + 1)
        expect(!isNeeded(s), "on the first day")
        for (index, change) in taste.enumerated() {
            change(s)
            expect(choices(s) != usual && !isNeeded(s), "taste \(index)")
            s.reset()
        }
        for (index, change) in changes.enumerated() {
            change(s)
            expect(isNeeded(s) && isNeeded(Settings(defaults: defaults)), "change \(index)")
            FactoryReset.run(s, updates, defaults: defaults)
            expect(choices(s) == usual && !isNeeded(s), "after the reset of change \(index)")
        }
        expect(FactoryReset.isNeeded(s, updates, opensAtLogin: true))
        updates.isAutomatic = false
        expect(isNeeded(s), "the daily check")
        FactoryReset.run(s, updates, defaults: defaults)
        expect(!isNeeded(s))
    }
    await test("every key of the settings is known to the reset") {
        let code = try String(contentsOf: repository.appendingPathComponent("Sources/NightOff/Model/Settings.swift"), encoding: .utf8)
        let pattern = try NSRegularExpression(pattern: "defaults\\.set\\([^\n]*?forKey: \"([^\"]+)\"\\)")
        let written = Set(pattern.matches(in: code, range: NSRange(code.startIndex..., in: code)).map { String(code[Range($0.range(at: 1), in: code)!]) })
        equal(written.subtracting(["lowBatteryHasWorked", "windowIsOpen"]), Set(Settings.keys))
    }
    await test("the settings begin with the first page, a window that is open stays where it is") {
        let navigation = SettingsNavigation(.about)
        navigation.open(nil, isOpen: true); equal(navigation.tab, .about)
        navigation.open(nil, isOpen: false); equal(navigation.tab, SettingsTab.allCases[0])
        for isOpen in [true, false] { navigation.open(.support, isOpen: isOpen); equal(navigation.tab, .support) }
    }
    await test("the theme goes along with macOS only when it is asked to") {
        let s = Settings(defaults: defaults)
        for isDark in [false, true] { s.isSystemDark = isDark; equal(s.shownTheme, .nightOff) }
        s.followsSystem = true
        equal(s.shownTheme, .dark)
        s.isSystemDark = false
        equal(s.shownTheme, .light)
        s.dayTheme = .aurora
        equal(s.shownTheme, .aurora); equal(s.theme, .nightOff, "the usual one is kept")
        defaults.removePersistentDomain(forName: name)
    }
    await test("the buttons: no zeros, no repetitions, not too many, the order is kept") {
        equal(QuickButtons.clean([0, 900, 60, 900, -5, 86_400, 1], limit: 6), [900, 60, 1])
        equal(QuickButtons.clean([1, 2, 3, 4, 5, 6, 7, 8], limit: 6), [1, 2, 3, 4, 5, 6])
        equal(QuickButtons.rows([1, 2, 3, 4]), [[1, 2, 3], [4]])
        equal(QuickButtons.rows([]), [])
        let s = Settings(defaults: defaults)
        s.setCaffeineButtons([1, 2, 3, 4, 5, 6])
        equal(s.caffeineButtons, [1, 2, 3, 4, 5, 0], "\"No limit\" is the sixth")
        defaults.removePersistentDomain(forName: name)
    }
    await test("\"No limit\" of Caffeine can stand anywhere, but it is always there and only once") {
        for (list, clean) in [([], [0]), ([600], [600, 0]), ([0, 600], [0, 600]), ([600, 0, 1200], [600, 0, 1200]), ([600, 600, 0, 600, 1200, 0], [600, 0, 1200]),
                              ([1, 2, 3, 4, 5, 6, 0], [1, 2, 3, 4, 5, 0]), ([0, 1, 2, 3, 4, 5, 6], [0, 1, 2, 3, 4, 5]), ([-5, 0, 86_400, 7], [0, 7])] {
            equal(QuickButtons.cleanCaffeine(list), clean, "\(list)")
        }
        let s = Settings(defaults: defaults)
        s.setCaffeineButtons([0, 1800, 3600])
        equal(Settings(defaults: defaults).caffeineButtons, [0, 1800, 3600], "after the next launch")
        // What version 2.6.1 has saved.
        defaults.set([1800, 7200], forKey: "caffeineButtons")
        equal(Settings(defaults: defaults).caffeineButtons, [1800, 7200, 0])
        defaults.removePersistentDomain(forName: name)
    }
    await test("a new button comes before \"No limit\" as long as that is the last one") {
        equal(TimeList.rows([600, 0]).map(\.hasNoLimit), [false, true])
        for (list, place) in [([600, 0], 1), ([0, 600], 2), ([0], 0), ([600], 1), ([], 0)] { equal(TimeList.place(in: TimeList.rows(list)), place, "\(list)") }
    }
    await test("the chosen time of Caffeine is always one of its buttons") {
        let s = Settings(defaults: defaults)
        s.caffeineTime = 3600
        s.setCaffeineButtons([600, 1200])
        equal(s.caffeineTime, 0, "one hour is gone")
        s.caffeineTime = 1200
        s.setCaffeineButtons([1200, 0, 600])
        equal(s.caffeineTime, 1200); equal(Settings(defaults: defaults).caffeineTime, 1200)
        defaults.removePersistentDomain(forName: name)
    }
    await test("zero is not remembered") {
        let s = Settings(defaults: defaults)
        s.ownTime = 0
        equal(Settings(defaults: defaults).ownTime, 2700)
        defaults.removePersistentDomain(forName: name)
    }
    await test("no buttons for sleep and lock: nothing to restore after") {
        let s = Settings(defaults: defaults)
        expect(s.canRestoreAfterWake)
        s.remove(.sleep)
        expect(s.canRestoreAfterWake)
        s.remove(.lock)
        expect(!s.canRestoreAfterWake)
        defaults.removePersistentDomain(forName: name)
    }
    await test("sysadminctl answers") {
        equal(ScreenLock.parse("2026-12-22 sysadminctl[1:2] screenLock delay is immediate"), .immediately)
        equal(ScreenLock.parse("screenLock delay is 300 seconds"), .delayed)
        equal(ScreenLock.parse("screenLock is off"), .off)
        equal(ScreenLock.parse(""), .unknown)
    }
    await test("Finder and Night Off are never asked to quit") {
        let list = RunningPrograms.toQuit(QuitRule())
        expect(!list.contains { $0.pid == getpid() })
        expect(!list.contains { $0.name == "Finder" })
        guard let one = list.first(where: { !$0.id.isEmpty }) else { return }
        var rule = QuitRule()
        rule.choose(ChosenApp(id: one.id, name: one.name), true)
        expect(!RunningPrograms.toQuit(rule).contains { $0.id == one.id }, "it is to stay open")
        rule.mode = .only
        equal(RunningPrograms.toQuit(rule), [], "nothing is chosen in this mode")
        rule.choose(ChosenApp(id: one.id, name: one.name), true)
        equal(Set(RunningPrograms.toQuit(rule).map(\.id)), [one.id])
    }
    await test("Tandem Sound only passes the sound on: it does not count as playing") {
        expect(!AudioActivity.soundingApps().contains { $0.name.contains("Tandem") })
        for id in ["com.ofkarat.tandemsound", "com.ab.tandemsound"] { expect(AudioActivity.isBystander(id), id) }
        expect(!AudioActivity.isBystander("com.ab.nightoff"))
        expect(!AudioActivity.isBystander("com.google.Chrome.helper"))
    }
    await test("a sound of a notification does not count as playing") {
        expect(AudioActivity.isBystander("com.apple.systemsoundserverd"))
        expect(!AudioActivity.isBystander("com.apple.Music"))
    }
}

/// One choice of any kind, compared by its value: a set is written down in any order.
private struct Choice: Equatable {
    let value: any Equatable

    static func == (one: Choice, other: Choice) -> Bool {
        func isSame<Value: Equatable>(_ value: Value) -> Bool { value == other.value as? Value }
        return isSame(one.value)
    }
}
