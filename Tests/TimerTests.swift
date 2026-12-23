// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A Mac whose clocks and sleep the tests control.
final class FakeClock {
    var sample = ClockSample(wall: Date(timeIntervalSince1970: 1_800_000_000), continuous: 5000, uptime: 4000)
    var now: Date { sample.wall }

    func run(_ seconds: TimeInterval) {
        sample.wall.addTimeInterval(seconds); sample.continuous += seconds; sample.uptime += seconds
    }
    /// The Mac sleeps: the uptime clock stands still.
    func sleep(_ seconds: TimeInterval) {
        sample.wall.addTimeInterval(seconds); sample.continuous += seconds
    }
    /// Somebody moves the clock.
    func moveClock(_ seconds: TimeInterval) { sample.wall.addTimeInterval(seconds) }
}

@MainActor private final class Rig {
    let clock = FakeClock()
    let store: TimerStore
    var timer: SleepTimer
    var fired = 0
    var ended = 0

    init(_ name: String = UUID().uuidString) {
        store = TimerStore(url: testRoot.appendingPathComponent("\(name).json"))
        timer = SleepTimer(store: store, clock: { [clock] in clock.sample }, ticksByItself: false)
        connect()
    }

    func connect() {
        timer.routine = { [unowned self] in self.fired += 1 }
        timer.onEnd = { [unowned self] in self.ended += 1 }
    }

    /// The app has crashed and was opened again.
    func relaunch() {
        timer = SleepTimer(store: store, clock: { [clock] in clock.sample }, ticksByItself: false)
        connect()
        timer.restore()
    }

    func start(minutes: Double, isExact: Bool = false) {
        timer.start(end: clock.now.addingTimeInterval(minutes * 60), isExact: isExact)
    }

    /// Runs awake, ticking every second.
    func run(_ seconds: Int) async {
        for _ in 0..<seconds { clock.run(1); timer.tick() }
        await settle()
    }

    func settle() async { for _ in 0..<5 { await Task.yield() } }
}

private extension Double {
    func rounded(toPlaces n: Int) -> Double { let k = pow(10, Double(n)); return (self * k).rounded() / k }
}

@MainActor func timerTests() async {
    await test("counts down and fires once") {
        let r = Rig()
        r.start(minutes: 1)
        equal(r.timer.phase, .running)
        equal(r.timer.secondsLeft, 60)
        await r.run(59)
        equal(r.timer.secondsLeft, 1)
        equal(r.fired, 0)
        await r.run(1)
        equal(r.fired, 1)
        equal(r.ended, 1)
        equal(r.timer.phase, .idle)
        await r.run(120)
        equal(r.fired, 1)
    }
    await test("+15 minutes") {
        let r = Rig()
        r.start(minutes: 1)
        let end = r.timer.active!.end
        await r.run(50)
        r.timer.extend()
        equal(r.timer.active!.end, end.addingTimeInterval(900))
        equal(r.timer.secondsLeft, 910)
        equal(r.store.load()?.end, end.addingTimeInterval(900), "the longer time is saved too")
        r.timer.extend()
        equal(r.timer.secondsLeft, 1810)
        await r.run(1809)
        equal(r.fired, 0)
        await r.run(1)
        equal(r.fired, 1)
    }
    await test("cancel") {
        let r = Rig()
        r.start(minutes: 30)
        r.timer.cancel()
        equal(r.timer.phase, .idle)
        equal(r.ended, 1)
        expect(r.store.load() == nil)
        await r.run(1900)
        equal(r.fired, 0)
    }
    await test("woke up after the set time: done, the Mac is not put to sleep") {
        let r = Rig()
        r.start(minutes: 30)
        await r.run(60)
        r.clock.sleep(7 * 3600)
        r.timer.tick()
        await r.settle()
        equal(r.fired, 0)
        equal(r.ended, 1)
        equal(r.timer.phase, .idle)
        expect(r.store.load() == nil)
    }
    await test("woke up seconds after the set time: still not put to sleep") {
        let r = Rig()
        r.start(minutes: 30)
        r.clock.sleep(30 * 60 + 2)
        r.timer.tick()
        await r.settle()
        equal(r.fired, 0)
        equal(r.timer.phase, .idle)
    }
    await test("woke up before the set time: goes on") {
        let r = Rig()
        r.start(minutes: 60)
        let end = r.timer.active!.end
        r.clock.sleep(40 * 60)
        r.timer.tick()
        equal(r.timer.phase, .running)
        equal(r.timer.active!.end, end)
        equal(r.timer.secondsLeft, 20 * 60)
        await r.run(20 * 60)
        equal(r.fired, 1)
    }
    await test("a late tick without sleep still fires, a very late one does not") {
        let r = Rig()
        r.start(minutes: 1)
        r.clock.run(65)
        r.timer.tick(); await r.settle()
        equal(r.fired, 1)
        let late = Rig()
        late.start(minutes: 1)
        late.clock.run(600)
        late.timer.tick(); await late.settle()
        equal(late.fired, 0)
    }
    await test("restored after a crash") {
        let r = Rig()
        r.start(minutes: 60, isExact: true)
        let saved = r.timer.active!
        await r.run(600)
        r.clock.run(300)
        r.relaunch()
        equal(r.timer.phase, .running)
        equal(r.timer.active, saved)
        equal(r.timer.secondsLeft, 45 * 60)
        await r.run(45 * 60)
        equal(r.fired, 1)
    }
    await test("opened again after the set time: not restored") {
        let r = Rig()
        r.start(minutes: 60)
        r.clock.run(3601)
        r.relaunch()
        equal(r.timer.phase, .idle)
        equal(r.fired, 0)
        expect(r.store.load() == nil)
    }
    await test("a crash during the night routine does not repeat it") {
        let r = Rig()
        r.start(minutes: 1)
        r.timer.routine = { [unowned r] in expect(r.store.load() == nil) }
        await r.run(60)
        r.relaunch()
        equal(r.timer.phase, .idle)
    }
    await test("a damaged file is ignored") {
        let r = Rig()
        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("{oops".utf8).write(to: r.store.url)
        r.relaunch()
        equal(r.timer.phase, .idle)
    }
    await test("the clock is moved: \"in 30 minutes\" stays 30 real minutes") {
        for jump in [3600.0, -3600.0, 7200.0] {
            let r = Rig()
            r.start(minutes: 30)
            await r.run(600)
            r.clock.moveClock(jump)
            r.timer.tick(); await r.settle()
            equal(r.timer.phase, .running)
            equal(r.timer.secondsLeft, 20 * 60)
            await r.run(20 * 60)
            equal(r.fired, 1)
        }
    }
    await test("the clock is moved: an exact time stays that time") {
        let r = Rig()
        r.start(minutes: 90, isExact: true)
        let end = r.timer.active!.end
        r.clock.moveClock(3600)
        r.timer.tick()
        equal(r.timer.active!.end, end)
        equal(r.timer.secondsLeft, 30 * 60)
        // moved past the time: somebody is at the Mac, no sleep
        r.clock.moveClock(3600)
        r.timer.tick(); await r.settle()
        equal(r.fired, 0)
        equal(r.timer.phase, .idle)
    }
    await test("a new time zone: \"in 30 minutes\" is the same moment") {
        let r = Rig()
        r.start(minutes: 30)
        let zone = NSTimeZone.default
        defer { NSTimeZone.default = zone }
        NSTimeZone.default = TimeZone(identifier: "Asia/Tokyo")!
        r.timer.timeZoneChanged()
        equal(r.timer.secondsLeft, 30 * 60)
    }
    await test("a new time zone: \"at 02:30\" is 02:30 there") {
        let zone = NSTimeZone.default
        defer { NSTimeZone.default = zone }
        NSTimeZone.default = TimeZone(identifier: "Europe/Kyiv")!
        let r = Rig()
        r.start(minutes: 5 * 60, isExact: true)
        let before = Calendar.current.dateComponents([.hour, .minute, .second], from: r.timer.active!.end)
        // An hour to the west: the same clock face comes an hour later.
        NSTimeZone.default = TimeZone(identifier: "Europe/Warsaw")!
        r.timer.timeZoneChanged()
        equal(Calendar.current.dateComponents([.hour, .minute, .second], from: r.timer.active!.end), before)
        equal(r.timer.secondsLeft, 6 * 3600)
        equal(r.store.load(), r.timer.active, "saved too")
        r.relaunch()
        equal(r.timer.secondsLeft, 6 * 3600)
    }
    await test("a timer of some seconds") {
        let r = Rig()
        r.timer.start(end: r.clock.now.addingTimeInterval(7), isExact: false)
        await r.run(6)
        equal(r.fired, 0)
        await r.run(1)
        equal(r.fired, 1)
    }
    await test("the moment comes in a background wake with the lid closed: nothing happens") {
        let r = Rig()
        r.start(minutes: 1)
        r.timer.isMacAsleep = { true }
        await r.run(60)
        equal(r.fired, 0)
        equal(r.ended, 1)
    }
    await test("something else has taken over: the timer goes away and is not restored") {
        let r = Rig()
        r.start(minutes: 10)
        r.timer.drop()
        equal(r.timer.phase, .idle)
        equal(r.fired, 0)
        r.relaunch()
        equal(r.timer.phase, .idle)
    }
    await test("a file of version 1.0 is read") {
        let r = Rig()
        let end = r.clock.now.addingTimeInterval(1200)
        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        r.timer.start(end: end, isExact: true)
        // The same file without what version 2.0 has added.
        var fields = try JSONSerialization.jsonObject(with: Data(contentsOf: r.store.url)) as! [String: Any]
        fields["wall"] = nil
        fields["zone"] = nil
        try JSONSerialization.data(withJSONObject: fields).write(to: r.store.url)
        r.relaunch()
        equal(r.timer.secondsLeft, 1200)
    }
    await test("wakes up once a minute while nobody sees the seconds") {
        equal(SleepTimer.delay(left: 3600, seconds: true), 1)
        equal(SleepTimer.delay(left: 3599.4, seconds: true).rounded(toPlaces: 3), 0.4)
        equal(SleepTimer.delay(left: 3600, seconds: false), 60)
        equal(SleepTimer.delay(left: 95, seconds: false), 35, "stops at a whole minute")
        equal(SleepTimer.delay(left: 60, seconds: false), 1, "the last minute goes by seconds")
        equal(SleepTimer.delay(left: 0.005, seconds: false), 0.02)
        // never skips the end or a warning
        for seconds in [true, false] {
            var left = 1000.3, seen: Set<Int> = []
            while left > 0 { left -= SleepTimer.delay(left: left, seconds: seconds); seen.insert(Int((left - 0.001).rounded(.up))) }
            expect(left > -0.05, "\(left)")
            for mark in [300, 120, 60, 30] { expect(seen.contains(mark), "\(mark)") }
        }
    }
    await test("while the seconds are on no screen, the exact moment stays the same") {
        let t = SleepTimer(store: nil)
        var firedAt: Date?, ticks = 0
        t.showsSeconds = { ticks += 1; return false }
        t.routine = { firedAt = Date() }
        let end = Date().addingTimeInterval(2.5)
        t.start(end: end, isExact: true)
        expect(await until(5) { firedAt != nil }, "did not fire")
        if let firedAt { expect(abs(firedAt.timeIntervalSince(end)) < 0.1, "\(firedAt.timeIntervalSince(end)) s off") }
        expect(ticks <= 4, "\(ticks) wake-ups")
    }
    await test("the real ticker fires on time") {
        let t = SleepTimer(store: TimerStore(url: testRoot.appendingPathComponent("real.json")))
        var firedAt: Date?
        t.routine = { firedAt = Date() }
        let end = Date().addingTimeInterval(2.5)
        t.start(end: end, isExact: false)
        try await Task.sleep(nanoseconds: 3_200_000_000)
        expect(firedAt != nil, "did not fire")
        if let firedAt { expect(abs(firedAt.timeIntervalSince(end)) < 0.3, "\(firedAt.timeIntervalSince(end)) s off") }
    }
}
