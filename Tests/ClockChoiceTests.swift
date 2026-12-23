// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func clockChoiceTests() async {
    let kyiv = calendar("Europe/Kyiv")
    let now = date(kyiv, 2026, 12, 22, 23, 10, 25)

    await test("untouched: goes along with the clock, nothing to start") {
        let choice = ClockChoice()
        expect(choice.isLive)
        equal(choice.result(now: now, calendar: kyiv).date, now)
        equal(choice.shownTime(now: now, calendar: kyiv), .init(hour: 23, minute: 10, second: 25))
        let settings = Settings(defaults: UserDefaults(suiteName: "com.ab.nightoff.tests.live")!)
        expect(settings.target(now: now, calendar: kyiv) == nil)
    }
    await test("the typed time has passed today: the date becomes tomorrow by itself") {
        var choice = ClockChoice()
        choice.setTime(.init(hour: 2, minute: 30))
        equal(choice.result(now: now, calendar: kyiv), .init(date: date(kyiv, 2026, 12, 23, 2, 30)))
        choice.setTime(.init(hour: 23, minute: 10, second: 26))
        equal(choice.result(now: now, calendar: kyiv), .init(date: date(kyiv, 2026, 12, 22, 23, 10, 26)))
    }
    await test("the date was chosen by the user: the time may have passed") {
        var choice = ClockChoice()
        choice.setDay(now, now: now, calendar: kyiv)
        choice.setTime(.init(hour: 2, minute: 30))
        equal(choice.result(now: now, calendar: kyiv), .init(date: date(kyiv, 2026, 12, 22, 2, 30), hasPassed: true))
        choice.move(days: 1, now: now, calendar: kyiv)
        equal(choice.result(now: now, calendar: kyiv), .init(date: date(kyiv, 2026, 12, 23, 2, 30)))
    }
    await test("from today to 30 days ahead") {
        var choice = ClockChoice()
        expect(!choice.canMove(days: -1, now: now, calendar: kyiv))
        for _ in 0..<40 { choice.move(days: 1, now: now, calendar: kyiv) }
        equal(choice.result(now: now, calendar: kyiv).date, date(kyiv, 2027, 1, 21, 23, 10))
        expect(!choice.canMove(days: 1, now: now, calendar: kyiv))
        expect(choice.canAdd(49 * 60, now: now, calendar: kyiv), "still the same day")
        expect(!choice.canAdd(3600, now: now, calendar: kyiv), "past the last day")
        expect(ClockChoice.isAllowed(date(kyiv, 2027, 1, 21, 23, 59), now: now, calendar: kyiv))
        expect(!ClockChoice.isAllowed(date(kyiv, 2027, 1, 22, 0, 0), now: now, calendar: kyiv))
        expect(!ClockChoice.isAllowed(date(kyiv, 2026, 12, 21, 23, 59), now: now, calendar: kyiv))
    }
    await test("adding goes on past midnight, the month and the year") {
        var choice = ClockChoice()
        choice.add(3600, now: now, calendar: kyiv)
        equal(choice.result(now: now, calendar: kyiv).date, date(kyiv, 2026, 12, 23, 0, 10, 25))
        choice.add(5 * 3600, now: now, calendar: kyiv)
        equal(choice.result(now: now, calendar: kyiv).date, date(kyiv, 2026, 12, 23, 5, 10, 25))
        let eve = date(kyiv, 2026, 12, 31, 23, 58)
        var late = ClockChoice()
        late.add(300, now: eve, calendar: kyiv)
        equal(late.result(now: eve, calendar: kyiv).date, date(kyiv, 2027, 1, 1, 0, 3))
    }
    await test("typing after adding works out the date again") {
        var choice = ClockChoice()
        choice.add(5 * 3600, now: now, calendar: kyiv)
        choice.setTime(.init(hour: 23, minute: 30))
        // The date had become the 23rd by adding; the user did not choose it.
        let result = choice.result(now: now, calendar: kyiv)
        expect(!result.hasPassed)
        expect(result.date > now)
    }
    await test("\"Now\" brings the running clock back") {
        var choice = ClockChoice()
        choice.add(900, now: now, calendar: kyiv)
        choice.reset()
        expect(choice.isLive)
    }
    await test("the clock goes forward: adding counts real hours, a missing time moves on") {
        // Kyiv, 28 March 2027: 03:00 becomes 04:00
        let night = date(kyiv, 2027, 3, 28, 2, 30)
        var choice = ClockChoice()
        choice.add(3600, now: night, calendar: kyiv)
        equal(choice.result(now: night, calendar: kyiv).date.timeIntervalSince(night), 3600)
        equal(choice.shownTime(now: night, calendar: kyiv), .init(hour: 4, minute: 30))
        var typed = ClockChoice()
        typed.setDay(night, now: night, calendar: kyiv)
        typed.setTime(.init(hour: 3, minute: 30))
        equal(typed.result(now: night, calendar: kyiv).date, date(kyiv, 2027, 3, 28, 4, 0))
    }
    await test("the clock goes back: adding an hour really adds an hour") {
        // Kyiv, 25 October 2026: 04:00 becomes 03:00
        let first = Schedule.nextDate(hour: 3, minute: 30, after: date(kyiv, 2026, 10, 25, 1, 0), calendar: kyiv)
        var choice = ClockChoice()
        choice.add(3600, now: first, calendar: kyiv)
        let result = choice.result(now: first, calendar: kyiv)
        equal(result.date.timeIntervalSince(first), 3600)
        equal(choice.shownTime(now: first, calendar: kyiv), .init(hour: 3, minute: 30), "the second 03:30")
    }
    await test("typing digits") {
        var minute = NumberEntry(range: 0...59)
        equal([3, 0].map { minute.type($0) }, [3, 30])
        equal(minute.type(7), 7, "a third digit begins a new number")
        equal(minute.type(5), 5, "75 is too much")
        minute.forget()
        equal([0, 5].map { minute.type($0) }, [0, 5])
        var hour = NumberEntry(range: 0...23)
        equal([2, 4].map { hour.type($0) }, [2, 4])
        var percent = NumberEntry(range: LowBatteryGuard.levels)
        equal([1, 5].map { percent.type($0) }, [5, 15], "never below the least")
    }
    await test("the arrows go round") {
        let hour = NumberEntry(range: 0...23), twelve = NumberEntry(range: 1...12)
        equal(hour.step(23, by: 1), 0); equal(hour.step(0, by: -1), 23); equal(hour.step(5, by: 30), 11)
        equal(twelve.step(12, by: 1), 1); equal(twelve.step(1, by: -1), 12)
    }
}
