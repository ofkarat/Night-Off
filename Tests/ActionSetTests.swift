// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func actionSetTests() async {
    let name = "com.ab.nightoff.tests.actions.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    func fresh() -> Settings {
        defaults.removePersistentDomain(forName: name)
        return Settings(defaults: defaults)
    }
    defer { defaults.removePersistentDomain(forName: name) }

    await test("the order, the removed ones and the switches are remembered") {
        let s = fresh()
        s.setDefault(.wifi, true)
        s.remove(.pause)
        s.moveAction(from: 5, to: 0)
        equal(s.actions.order, [.quitApps, .sleep, .lock, .mute, .wifi, .bluetooth]); equal(s.actions.removed, [.pause]); equal(s.selection, [.sleep, .lock, .wifi])
        let again = Settings(defaults: defaults)
        equal(again.actions, s.actions, "the next launch"); equal(again.chosen, s.chosen)
    }
    await test("a removed action is never done, whatever is pressed") {
        let s = fresh()
        s.remove(.sleep)
        s.choose(.sleep, true)
        s.choose(NightAction.allCases)
        expect(!s.selection.contains(.sleep))
        s.forgetChoice()
        expect(!s.selection.contains(.sleep))
        expect(s.lowBatterySelection.contains(.sleep), "the low charge puts the Mac to sleep in any case")
        // Put back it comes last, with its switch as it was.
        s.putBack(.sleep)
        equal(s.actions.order.last, .sleep); equal(s.selection, [.lock, .pause, .sleep]); equal(s.actions.removed, [])
    }
    await test("everything may be removed, and the usual set comes back") {
        let s = fresh()
        for action in NightAction.allCases { s.remove(action) }
        equal(s.selection, []); equal(s.actions.order, []); equal(s.actions.removed, NightAction.allCases)
        equal(Settings(defaults: defaults).actions.order, [])
        s.restoreStandardActions()
        equal(s.actions, .standard); equal(s.selection, [.sleep, .lock, .pause])
    }
    await test("a press in the main window lasts until the timer goes off or the next launch") {
        let s = fresh()
        s.choose(.mute, true)
        s.choose(.sleep, false)
        equal(s.selection, [.lock, .pause, .mute])
        equal(Settings(defaults: defaults).selection, [.sleep, .lock, .pause], "the next launch")
        s.forgetChoice()
        equal(s.selection, [.sleep, .lock, .pause], "the timer has gone off")
    }
    await test("the switch in Settings reaches the main window at once") {
        let s = fresh()
        s.choose(.mute, true)
        s.setDefault(.bluetooth, true)
        equal(s.selection, [.sleep, .lock, .pause, .mute, .bluetooth])
        s.setDefault(.pause, false)
        equal(s.selection, [.sleep, .lock, .mute, .bluetooth])
        s.forgetChoice()
        equal(s.selection, [.sleep, .lock, .bluetooth])
    }
    await test("the order of the buttons does not change the order of the night") {
        let s = fresh()
        s.restoresAfterWake = false
        for action in NightAction.allCases { s.setDefault(action, true) }
        equal(s.selection.first, .sleep)
        let mac = FakeMac.busy()
        await mac.run(Set(s.selection), restores: false)
        let order = ["pause", "mute Headphones", "quit Notes", "bluetooth off", "wifi off", "lock", "sleep"].map { mac.steps.firstIndex(of: $0) ?? -1 }
        equal(order, order.sorted()); expect(!order.contains(-1), "\(mac.steps)")
    }
    await test("broken or foreign lists") {
        expect(ActionSet(stored: nil) == nil); expect(ActionSet(stored: "x") == nil); expect(ActionSet(stored: [String: [String]]()) == nil)
        let set = ActionSet(stored: ["order": ["sleep", "dance", "sleep", "pause"], "removed": ["pause", "wifi"], "on": ["sleep", "dance"]])
        equal(set?.order, [.sleep, .pause, .lock, .mute, .bluetooth, .quitApps]); equal(set?.removed, [.wifi]); equal(set?.on, [.sleep])
    }
    await test("a dragged row") {
        let rows: [CGFloat] = [50, 50, 80, 50]
        func place(_ start: Int, _ distance: CGFloat) -> [CGFloat] { let p = Reorder.place(heights: rows, start: start, distance: distance); return [CGFloat(p.index), p.offset] }
        equal(place(0, 0), [0, 0]); equal(place(0, 20), [0, 20])
        equal(place(0, 30), [1, -20], "past the middle of the next one"); equal(place(0, 1000)[0], 3); equal(place(3, -1000)[0], 0)
        equal(place(2, -30), [1, 20]); equal(place(3, -41), [2, 39])
        equal(place(9, 5), [9, 0], "a row that is not there")
    }
}
