// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Remembers what macOS was asked for.
@MainActor private final class FakeLock: WakeLock {
    var held: (display: Bool, seconds: TimeInterval?)?
    var holds = 0
    var refuses = false

    func hold(display: Bool, for seconds: TimeInterval?) -> Bool {
        if refuses { held = nil; return false }
        held = (display, seconds)
        holds += 1
        return true
    }
    func release() { held = nil }
}

@MainActor func caffeineTests() async {
    let name = "com.ab.nightoff.tests.caffeine.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    func rig() -> (Caffeine, FakeLock, FakeClock, Settings) {
        defaults.removePersistentDomain(forName: name)
        let clock = FakeClock(), lock = FakeLock(), settings = Settings(defaults: defaults)
        return (Caffeine(settings: settings, lock: lock, clock: { clock.sample }, endsByItself: false), lock, clock, settings)
    }

    await test("until its time and not longer") {
        let (caffeine, lock, clock, _) = rig()
        var starts = 0
        caffeine.onStart = { starts += 1 }
        caffeine.start(seconds: 3600)
        equal(lock.held?.seconds, 3600); equal(lock.held?.display, true)
        equal(caffeine.session?.secondsLeft(at: clock.now), 3600); equal(caffeine.session?.partLeft(at: clock.now), 1)
        clock.run(1800); caffeine.look()
        equal(caffeine.session?.secondsLeft(at: clock.now), 1800); equal(caffeine.session?.partLeft(at: clock.now), 0.5)
        clock.run(1800); caffeine.look()
        expect(!caffeine.isOn && lock.held == nil); equal(starts, 1)
    }
    await test("without a limit: only a hand turns it off") {
        let (caffeine, lock, clock, _) = rig()
        caffeine.start(seconds: 0)
        expect(lock.held != nil && lock.held?.seconds == nil)
        clock.run(1_000_000); caffeine.look()
        expect(caffeine.isOn); expect(caffeine.session?.secondsLeft(at: clock.now) == nil); equal(caffeine.session?.partLeft(at: clock.now), 1)
        caffeine.extend(by: 1800)
        expect(caffeine.session?.end == nil)
        caffeine.stop()
        expect(!caffeine.isOn && lock.held == nil)
    }
    await test("a new time counts from this minute, more time is added to the end") {
        let (caffeine, lock, clock, _) = rig()
        var starts = 0
        caffeine.onStart = { starts += 1 }
        caffeine.start(seconds: 3600)
        clock.run(600)
        caffeine.start(seconds: 7200)
        equal(caffeine.session?.secondsLeft(at: clock.now), 7200); equal(lock.held?.seconds, 7200)
        caffeine.extend(by: 1800)
        equal(caffeine.session?.secondsLeft(at: clock.now), 9000); equal(lock.held?.seconds, 9000)
        equal(starts, 1, "it has been on all the time")
    }
    await test("the display is let go and held again at once") {
        let (caffeine, lock, clock, settings) = rig()
        settings.keepsDisplayOn = false
        caffeine.renew()
        expect(lock.held == nil, "nothing to renew")
        caffeine.start(seconds: 3600)
        equal(lock.held?.display, false)
        clock.run(100)
        settings.keepsDisplayOn = true
        caffeine.renew()
        equal(lock.held?.display, true); equal(lock.held?.seconds, 3500)
    }
    await test("the user has put the Mac to sleep: it goes on until its time") {
        let (caffeine, lock, clock, _) = rig()
        caffeine.start(seconds: 3600)
        clock.sleep(2400); caffeine.look()
        equal(caffeine.session?.secondsLeft(at: clock.now), 1200); equal(lock.held?.seconds, 1200)
        clock.sleep(1200); caffeine.look()
        expect(!caffeine.isOn, "its time has passed during sleep")
    }
    await test("the clock is moved: an hour stays an hour") {
        for jump in [7200.0, -7200] {
            let (caffeine, lock, clock, _) = rig()
            caffeine.start(seconds: 3600)
            clock.run(600); clock.moveClock(jump); caffeine.look()
            equal(caffeine.session?.secondsLeft(at: clock.now), 3000); equal(lock.held?.seconds, 3000)
            expect(abs((caffeine.session?.partLeft(at: clock.now) ?? 0) - 5.0 / 6) < 0.001)
        }
    }
    await test("macOS refuses: it is not on, and nobody is told that it is") {
        let (caffeine, lock, _, _) = rig()
        var starts = 0
        caffeine.onStart = { starts += 1 }
        lock.refuses = true
        caffeine.start(seconds: 60)
        expect(!caffeine.isOn); equal(starts, 0)
    }
    await test("the timer and Caffeine never run together") {
        let (caffeine, _, clock, _) = rig()
        let timer = SleepTimer(store: nil, clock: { clock.sample }, ticksByItself: false)
        timer.onStart = { caffeine.stop() }
        caffeine.onStart = { timer.cancel() }
        timer.start(end: clock.now.addingTimeInterval(600), isExact: false)
        caffeine.start(seconds: 60)
        equal(timer.phase, .idle); expect(caffeine.isOn)
        timer.start(end: clock.now.addingTimeInterval(600), isExact: false)
        equal(timer.phase, .running); expect(!caffeine.isOn)
    }
    await test("it ends by itself, without looking at the clock in between") {
        let settings = Settings(defaults: defaults), lock = FakeLock()
        let caffeine = Caffeine(settings: settings, lock: lock)
        let started = Date()
        caffeine.start(seconds: 1)
        expect(await until(4) { !caffeine.isOn }, "still on")
        let took = Date().timeIntervalSince(started)
        expect(took > 0.9 && took < 1.8, "\(took) s"); equal(lock.holds, 1)
    }
}
