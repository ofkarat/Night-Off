// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func quietWatchTests() async {
    let player = SoundingApp(pid: 1, name: "Player"), other = SoundingApp(pid: 2, name: "Other")

    /// The clock of the made-up Mac goes on while the watch works.
    func watch(_ mac: FakeMac, _ body: @escaping (QuietWatch, FakeMac) async -> Void) async {
        let watch = QuietWatch(actions: mac, clock: { [clock = mac.clock] in clock.run(0.5); return clock.sample }, pace: 0.002)
        let task = Task { @MainActor in await watch.watch() }
        await body(watch, mac)
        await task.value
    }

    await test("plays by itself after waking up: Pause again") {
        let mac = FakeMac()
        mac.playing = [player]
        await watch(mac) { _, _ in }
        equal(mac.steps, ["pause"])
    }
    await test("still locked: watches on, then eight seconds more") {
        let mac = FakeMac()
        mac.isScreenLocked = true
        await watch(mac) { _, mac in
            try? await Task.sleep(nanoseconds: 30_000_000)
            mac.playing = [player]
            _ = await until { mac.steps == ["pause"] }
            mac.unlock()
        }
        equal(mac.steps, ["pause"])
    }
    await test("turned on by the user: left alone") {
        let mac = FakeMac()
        mac.secondsSinceInput = 0.1
        await watch(mac) { _, mac in
            // The screen is unlocked for a while, then a click starts the player.
            for _ in 0..<3 { await Task.yield() }
            try? await Task.sleep(nanoseconds: 4_000_000)
            mac.playing = [player]
        }
        equal(mac.steps, [])
    }
    await test("paused by Night Off and started again by the user: left alone") {
        let mac = FakeMac()
        mac.isScreenLocked = true
        mac.playing = [player]
        await watch(mac) { _, mac in
            _ = await until { mac.steps == ["pause"] }
            try? await Task.sleep(nanoseconds: 40_000_000)
            mac.playing = [player]
            try? await Task.sleep(nanoseconds: 40_000_000)
            mac.unlock()
        }
        equal(mac.steps, ["pause"])
        _ = other
    }
    await test("stops when told to") {
        let mac = FakeMac()
        mac.isScreenLocked = true
        let watch = QuietWatch(actions: mac, clock: { mac.clock.sample }, pace: 0.002)
        watch.start()
        expect(watch.isWatching)
        watch.stop()
        expect(!watch.isWatching)
        mac.playing = [player]
        try await Task.sleep(nanoseconds: 30_000_000)
        equal(mac.steps, [])
    }
}
