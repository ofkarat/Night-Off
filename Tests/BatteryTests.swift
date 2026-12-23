// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func batteryTests() async {
    func on(_ level: Int) -> PowerReading { PowerReading(level: level, onBattery: true) }
    func plugged(_ level: Int) -> PowerReading { PowerReading(level: level, onBattery: false) }

    await test("works at the threshold, not above it") {
        var guarded = LowBatteryGuard()
        equal(guarded.look(at: on(11), isOn: true, threshold: 10), .none)
        equal(guarded.look(at: on(10), isOn: true, threshold: 10), .warn)
        expect(guarded.isWarning)
    }
    await test("switched off or on power: nothing") {
        var guarded = LowBatteryGuard()
        equal(guarded.look(at: on(3), isOn: false, threshold: 10), .none)
        equal(guarded.look(at: plugged(3), isOn: true, threshold: 10), .none)
    }
    await test("once per discharge") {
        var guarded = LowBatteryGuard()
        equal(guarded.look(at: on(10), isOn: true, threshold: 10), .warn)
        guarded.warningEnded()
        for level in [10, 9, 8, 12, 14, 7] { equal(guarded.look(at: on(level), isOn: true, threshold: 10), .none, "\(level)") }
    }
    await test("again after the charge has risen by five percent") {
        var guarded = LowBatteryGuard(hasWorked: true)
        equal(guarded.look(at: on(14), isOn: true, threshold: 10), .none)
        expect(guarded.hasWorked)
        equal(guarded.look(at: on(15), isOn: true, threshold: 10), .none)
        expect(!guarded.hasWorked)
        equal(guarded.look(at: on(10), isOn: true, threshold: 10), .warn)
    }
    await test("again after the power was connected") {
        var guarded = LowBatteryGuard(hasWorked: true)
        equal(guarded.look(at: plugged(8), isOn: true, threshold: 10), .none)
        equal(guarded.look(at: on(8), isOn: true, threshold: 10), .warn)
    }
    await test("Caffeine is turned on during the same discharge: once more") {
        var guarded = LowBatteryGuard()
        _ = guarded.look(at: on(10), isOn: true, threshold: 10)
        guarded.warningEnded()
        equal(guarded.look(at: on(9), isOn: true, threshold: 10), .none)
        guarded.rearm()
        equal(guarded.look(at: on(9), isOn: true, threshold: 10), .warn)
    }
    await test("the power is connected during the last minute: called off") {
        var guarded = LowBatteryGuard()
        _ = guarded.look(at: on(10), isOn: true, threshold: 10)
        equal(guarded.look(at: on(9), isOn: true, threshold: 10), .none, "the minute goes on")
        equal(guarded.look(at: plugged(9), isOn: true, threshold: 10), .callOff)
        expect(!guarded.isWarning)
        var off = LowBatteryGuard()
        _ = off.look(at: on(10), isOn: true, threshold: 10)
        equal(off.look(at: on(10), isOn: false, threshold: 10), .callOff, "switched off in Settings")
    }
    await test("a made-up source tells about changes") {
        let file = testRoot.appendingPathComponent("battery.txt")
        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try "50 power".write(to: file, atomically: true, encoding: .utf8)
        let source = TrialPowerSource(file: file)
        equal(source.reading, plugged(50))
        var changes = 0
        source.onChange = { changes += 1 }
        try "8 battery".write(to: file, atomically: true, encoding: .utf8)
        expect(await until { changes == 1 })
        equal(source.reading, on(8))
    }
    await test("the last minute is not restored and cannot be extended") {
        let clock = FakeClock()
        let timer = SleepTimer(kind: .battery, store: nil, clock: { clock.sample }, ticksByItself: false)
        timer.start(end: clock.now.addingTimeInterval(60), isExact: false)
        timer.extend()
        equal(timer.secondsLeft, 60)
        timer.cancel()
        timer.restore()
        equal(timer.phase, .idle)
    }
}
