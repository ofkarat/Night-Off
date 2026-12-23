// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func restorerTests() async {
    let all = Set(NightAction.allCases)
    func saved(_ mac: FakeMac) -> Restorer.Record? {
        (try? Data(contentsOf: mac.file)).flatMap { try? JSONDecoder().decode(Restorer.Record.self, from: $0) }
    }

    await test("Wi-Fi and Bluetooth come back before the password, the sound after it") {
        let mac = FakeMac.busy()
        equal(await mac.run(all), .wokeUp)
        expect(await until { mac.bluetoothState == .on && mac.wifi == ["en0"] })
        expect(mac.isScreenLocked)
        try await Task.sleep(nanoseconds: 50_000_000)
        expect(mac.outputs["Headphones"]!.isMuted && mac.outputs["Speakers"]!.isMuted, "silent until the screen is unlocked")
        expect(mac.restorer.isWaiting, "the app does not quit yet")
        var done = false
        mac.restorer.onDone = { done = true }
        mac.unlock()
        expect(await until { done })
        expect(!mac.outputs.values.contains(where: \.isMuted))
        expect(!mac.restorer.isWaiting)
        expect(!FileManager.default.fileExists(atPath: mac.file.path))
    }
    await test("nothing comes back while the screen is dark") {
        let mac = FakeMac.busy()
        mac.wakesByItself = false
        Task { await mac.run(all) }
        expect(await until { mac.steps.last == "sleep" })
        // A background wake: macOS works with the lid closed.
        mac.watcher.noteWake()
        try await Task.sleep(nanoseconds: 80_000_000)
        equal(mac.bluetoothState, .off)
        equal(mac.wifi, [])
        mac.isScreenLit = true
        expect(await until { mac.bluetoothState == .on && mac.wifi == ["en0"] })
        mac.unlock()
        expect(await until { !mac.restorer.isWaiting })
    }
    await test("only what Night Off has switched off comes back") {
        let mac = FakeMac.busy()
        mac.bluetoothState = .off
        mac.wifi = []
        mac.outputs["Headphones"]?.isMuted = true
        await mac.run(all)
        mac.unlock()
        expect(await until { !mac.restorer.isWaiting })
        equal(mac.bluetoothState, .off)
        equal(mac.wifi, [])
        expect(mac.outputs["Headphones"]!.isMuted)
        expect(!mac.steps.contains { $0.hasSuffix(" on") || $0.hasPrefix("unmute") }, "\(mac.steps)")
    }
    await test("written to disk before anything is changed") {
        let mac = FakeMac.busy()
        mac.after = { step in
            let record = saved(mac)
            switch step {
            case "mute Headphones": expect(record?.outputs.map(\.uid) == ["Headphones"], step)
            case "bluetooth off": expect(record?.bluetooth == true, step)
            case "mute Speakers": expect(record?.outputs.map(\.uid) == ["Headphones", "Speakers"], step)
            case "wifi off": expect(record?.wifi == ["en0"], step)
            default: break
            }
        }
        await mac.run(all)
        await mac.restorer.restoreNow()
    }
    await test("a crash at any moment: the next launch gives everything back") {
        for step in ["mute Headphones", "bluetooth off", "mute Speakers", "wifi off", "lock", "sleep"] {
            let mac = FakeMac.busy()
            mac.wakesByItself = false
            var left: Data?
            mac.after = { if $0 == step { left = try? Data(contentsOf: mac.file); mac.after = nil; mac.routine.cancel() } }
            // What the disk and the Mac look like at the moment of the crash.
            var crashed: (outputs: [String: FakeMac.Output], bluetooth: BluetoothState, wifi: Set<String>)?
            let cancel = mac.after
            mac.after = { name in
                if name == step { crashed = (mac.outputs, mac.bluetoothState, mac.wifi) }
                cancel?(name)
            }
            await mac.run(all)

            let next = FakeMac.busy()
            next.outputs = crashed!.outputs
            next.bluetoothState = crashed!.bluetooth
            next.wifi = crashed!.wifi
            try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
            try left!.write(to: next.file)
            next.restorer.restoreAfterCrash()
            expect(await until { !next.restorer.isWaiting }, step)
            expect(!next.outputs.values.contains(where: \.isMuted), step)
            equal(next.bluetoothState, .on, step)
            equal(next.wifi, ["en0"], step)
            expect(!FileManager.default.fileExists(atPath: next.file.path), step)
        }
    }
    await test("switched off in Settings: nothing comes back") {
        let mac = FakeMac.busy()
        await mac.run(all, restores: false)
        mac.unlock()
        try await Task.sleep(nanoseconds: 50_000_000)
        expect(!mac.restorer.isWaiting)
        equal(mac.bluetoothState, .off)
        equal(mac.wifi, [])
        mac.restorer.restoreAfterCrash()
        try await Task.sleep(nanoseconds: 50_000_000)
        equal(mac.bluetoothState, .off)
    }
    await test("neither sleep nor lock: nothing to wait for, all stays off") {
        let mac = FakeMac.busy()
        equal(await mac.run([.mute, .wifi]), .done)
        expect(!mac.restorer.isWaiting)
        equal(mac.wifi, [])
    }
    await test("headphones that connect later get their sound back") {
        let mac = FakeMac.busy()
        await mac.run(all)
        mac.outputs["Headphones"]?.isConnected = false
        mac.unlock()
        expect(await until { !mac.outputs["Speakers"]!.isMuted })
        expect(mac.restorer.isWaiting)
        equal(saved(mac)?.outputs.map(\.uid), ["Headphones"])
        mac.outputs["Headphones"]?.isConnected = true
        expect(await until { !mac.restorer.isWaiting })
        expect(!mac.outputs["Headphones"]!.isMuted)
    }
    await test("Wi-Fi does not turn on at once: tried again") {
        let mac = FakeMac.busy()
        await mac.run([.wifi, .sleep])
        mac.wifiReason = "busy"
        expect(await until { mac.steps.contains("wifi on") })
        equal(mac.wifi, [])
        mac.wifiReason = nil
        expect(await until { mac.wifi == ["en0"] })
    }
    await test("the app quits while something is off: everything back at once") {
        let mac = FakeMac.busy()
        await mac.run(all)
        await mac.restorer.restoreNow()
        expect(!mac.outputs.values.contains(where: \.isMuted))
        equal(mac.bluetoothState, .on)
        equal(mac.wifi, ["en0"])
        expect(!mac.restorer.isWaiting)
    }
}
