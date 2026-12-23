// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// From the settings of older versions to the current ones.
@MainActor func migrationTests() async {
    let name = "com.ab.nightoff.tests.migration.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    /// What version 2.1 took for the usual order.
    let oldOrder = ["pause", "mute", "quitApps", "bluetooth", "wifi", "lock", "sleep"]
    func set(_ order: [String], removed: [String] = [], on: [String]) -> [String: [String]] { ["order": order, "removed": removed, "on": on] }
    /// Twice: the second launch must not change anything.
    func launch(_ old: [String: Any], _ check: (Settings) -> Void) {
        defaults.removePersistentDomain(forName: name)
        old.forEach { defaults.set($1, forKey: $0) }
        for _ in 1...2 { check(Settings(defaults: defaults)) }
        for key in Migration.oldKeys { expect(defaults.object(forKey: key) == nil, "\(key) is left behind") }
        defaults.removePersistentDomain(forName: name)
    }

    await test("version 2.1: the actions and the buttons of \"Countdown\", the usual order becomes the new one") {
        launch(["durationActions": set(oldOrder, on: ["pause", "wifi", "sleep"]), "clockActions": set(oldOrder, on: ["mute"]),
                "durationButtons": [600, 60], "additionButtons": [300], "duration": 5415, "theme": "night", "icon": "aurora", "warning": 120, "language": "ru",
                "lowBattery": true, "lowBatteryLevel": 20, "restoreAfterWake": false, "windowIsOpen": false]) { s in
            equal(s.actions.order, NightAction.standardOrder); equal(s.selection, [.sleep, .pause, .wifi])
            equal(s.buttons, [600, 60]); equal(s.ownTime, 5400, "the panel has no seconds")
            equal(s.theme, .nightOff); equal(s.icon, .aurora); equal(s.warning, 120); equal(s.language, .ru)
            expect(s.sleepsOnLowBattery && !s.restoresAfterWake && !s.isWindowOpen); equal(s.lowBatteryLevel, 20)
        }
    }
    await test("version 2.1: an order of the user's own is kept") {
        launch(["durationActions": set(["sleep", "pause", "lock", "mute", "wifi"], removed: ["quitApps", "bluetooth"], on: ["sleep", "mute"])]) { s in
            equal(s.actions.order, [.sleep, .pause, .lock, .mute, .wifi]); equal(s.actions.removed, [.quitApps, .bluetooth]); equal(s.selection, [.sleep, .mute])
        }
        // With a removed action the rest may still stand in the usual order.
        launch(["durationActions": set(oldOrder.filter { $0 != "wifi" }, removed: ["wifi"], on: ["sleep"])]) { s in
            equal(s.actions.order, NightAction.standardOrder.filter { $0 != .wifi }); equal(s.actions.removed, [.wifi])
        }
    }
    await test("version 2.1: \"Same as the system\" becomes Night Off, the other themes stay") {
        for (old, new) in ["auto": Theme.nightOff, "light": .light, "dark": .dark, "night": .nightOff] {
            launch(["theme": old]) { s in equal(s.theme, new, old); expect(!s.followsSystem) }
        }
    }
    await test("version 2.0 had one set of actions") {
        launch(["mode": "clock", "duration": 30, "muteSound": true, "wifiOff": true, "lockScreen": false, "durationButtons": [60, 120]]) { s in
            equal(s.selection, [.sleep, .pause, .mute, .wifi]); equal(s.actions.order, NightAction.standardOrder)
            equal(s.buttons, [60, 120]); equal(s.ownTime, 60, "a minute at least")
        }
    }
    await test("version 1.0") {
        launch(["mode": "clock", "minutes": 95, "clockTime": 65, "theme": "dark", "language": "uk", "warning": 120, "stopPlayback": false, "lockScreen": false]) { s in
            equal(s.ownTime, 95 * 60); equal(s.theme, .dark); equal(s.language, .uk); equal(s.warning, 120); equal(s.selection, [.sleep])
        }
    }
    await test("what version 2.2 has saved is never overwritten") {
        launch(["actions": set(["lock", "sleep"], on: ["lock"]), "durationActions": set(oldOrder, on: ["mute"]), "buttons": [7], "durationButtons": [9], "ownTime": 600, "duration": 60]) { s in
            equal(s.selection, [.lock]); equal(s.buttons, [7]); equal(s.ownTime, 600)
        }
    }
    await test("a running timer of version 2.1 goes on") {
        let end = Date(timeIntervalSince1970: 1_800_000_000 + 1200), store = TimerStore(url: testRoot.appendingPathComponent("from21.json"))
        let timer = SleepTimer(store: store, clock: { FakeClock().sample }, ticksByItself: false)
        timer.start(end: end, isExact: false, actions: [.pause, .sleep])
        var fields = try JSONSerialization.jsonObject(with: Data(contentsOf: store.url)) as! [String: Any]
        fields["mode"] = "duration"
        try JSONSerialization.data(withJSONObject: fields).write(to: store.url)
        let again = SleepTimer(store: store, clock: { FakeClock().sample }, ticksByItself: false)
        again.restore()
        equal(again.secondsLeft, 1200); equal(again.active?.actions, [.pause, .sleep])
    }
}
