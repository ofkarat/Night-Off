// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import IOKit

@MainActor func routineTests() async {
    let all = Set(NightAction.allCases)
    let whole = ["pause", "mute Headphones", "quit Notes", "quit Music", "bluetooth off", "mute Speakers", "wifi off", "lock", "sleep"]
    /// The steps without those that give things back.
    func forward(_ mac: FakeMac) -> [String] { mac.steps.filter { !$0.hasSuffix(" on") && !$0.hasPrefix("unmute") } }

    await test("the order: pause, sound, programs, Bluetooth, Wi-Fi, lock, sleep") {
        let mac = FakeMac.busy()
        equal(await mac.run(all), .wokeUp)
        equal(forward(mac), whole)
        equal(NightAction.allCases, [.pause, .mute, .quitApps, .bluetooth, .wifi, .lock, .sleep])
    }
    await test("out of the box: pause, lock and sleep only") {
        let mac = FakeMac.busy()
        await mac.run(Set(NightAction.allCases.filter(\.isOnByDefault)))
        equal(mac.steps, ["pause", "lock", "sleep"])
    }
    await test("each action alone") {
        let expected: [NightAction: [String]] = [
            .pause: ["pause"], .mute: ["mute Headphones"], .quitApps: ["quit Notes", "quit Music"], .bluetooth: ["bluetooth off"],
            .wifi: ["wifi off"], .lock: ["lock"], .sleep: ["sleep"],
        ]
        for action in NightAction.allCases {
            let mac = FakeMac.busy()
            await mac.run([action], restores: false)
            equal(mac.steps, expected[action]!, action.rawValue)
        }
    }
    await test("all programs but the chosen ones, or only the chosen ones") {
        var rule = QuitRule()
        rule.choose(ChosenApp(id: "com.apple.Music", name: "Music"), true)
        var mac = FakeMac.busy()
        await mac.run([.quitApps], restores: false, quits: rule)
        equal(mac.steps, ["quit Notes"])
        rule.mode = .only
        mac = .busy()
        await mac.run([.quitApps], restores: false, quits: rule)
        equal(mac.steps, [], "what was to stay open is not closed because the mode has changed")
        rule.choose(ChosenApp(id: "com.apple.Notes", name: "Notes"), true)
        mac = .busy()
        await mac.run([.quitApps], restores: false, quits: rule)
        equal(mac.steps, ["quit Notes"])
    }
    await test("nothing is playing: no Pause") {
        let mac = FakeMac()
        await mac.run()
        equal(mac.steps, ["lock", "sleep"])
    }
    await test("a failure of one step does not stop the others") {
        let mac = FakeMac.busy()
        mac.pauseWorks = false
        mac.outputs["Headphones"]?.works = false
        mac.stubborn = [10, 11]
        mac.bluetoothWorks = false
        mac.wifiReason = "no"
        mac.lockCode = 5
        await mac.run(all)
        equal(forward(mac), ["pause", "mute Headphones", "quit Notes", "quit Music", "bluetooth off", "wifi off", "lock", "sleep"])
        let poor = FakeMac.busy()
        poor.bluetoothState = .unavailable
        poor.wifi = []
        poor.lockCode = nil
        await poor.run(all)
        equal(forward(poor), ["pause", "mute Headphones", "quit Notes", "quit Music", "lock", "sleep"])
        let denied = FakeMac.busy()
        denied.bluetoothState = .notAllowed
        await denied.run([.bluetooth, .sleep])
        equal(denied.steps, ["sleep"], "no question at night")
    }
    await test("a program with an unsaved document stays open, the rest goes on") {
        let mac = FakeMac.busy()
        mac.stubborn = [10]
        await mac.run([.quitApps, .sleep])
        equal(mac.steps, ["quit Notes", "quit Music", "sleep"])
        equal(mac.programs.map(\.name), ["Notes"])
    }
    await test("sleep does not begin: the spare way, once") {
        let mac = FakeMac(); mac.firstWayWorks = false
        equal(await mac.run(), .wokeUp)
        equal(mac.steps, ["lock", "sleep", "spare"])
        let stubborn = FakeMac(); stubborn.firstWayWorks = false; stubborn.spareWayWorks = false; stubborn.sleepResult = kIOReturnNotPermitted
        equal(await stubborn.run(), .interrupted)
        equal(stubborn.steps, ["lock", "sleep", "spare"])
    }
    await test("done as soon as the Mac has woken up") {
        let mac = FakeMac()
        mac.wakesByItself = false
        var outcome: NightRoutine.Outcome?
        Task { outcome = await mac.run() }
        expect(await until { mac.steps.last == "sleep" })
        try await Task.sleep(nanoseconds: 60_000_000)
        expect(outcome == nil, "still asleep")
        mac.wake()
        expect(await until { outcome != nil })
        equal(outcome, .wokeUp)
        expect(!mac.routine.isRunning)
    }
    await test("the lid is closed during the steps: no second sleep") {
        for step in whole.dropLast() {
            let mac = FakeMac.busy()
            mac.after = { if $0 == step { mac.clock.sleep(3600) } }
            equal(await mac.run(all), .interrupted, step)
            expect(!mac.steps.contains("sleep"), step)
        }
    }
    await test("cancelled at every step: the rest does not happen, everything comes back") {
        for (index, step) in whole.enumerated() {
            let mac = FakeMac.busy()
            mac.wakesByItself = false
            mac.after = { if $0 == step { mac.routine.cancel() } }
            equal(await mac.run(all), .cancelled, step)
            let done = forward(mac)
            expect(done.count <= index + 2, "\(step): \(done)") // both programs are asked in one step
            expect(!mac.outputs.values.contains(where: \.isMuted), "\(step): the sound")
            equal(mac.bluetoothState, .on, step)
            equal(mac.wifi, ["en0"], step)
            expect(!FileManager.default.fileExists(atPath: mac.file.path), "\(step): nothing is left on disk")
        }
    }
}
