// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

func calendar(_ zone: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: zone)!
    return c
}

func date(_ c: Calendar, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int = 0) -> Date {
    c.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
}

@MainActor func scheduleTests() async {
    let kyiv = calendar("Europe/Kyiv")

    await test("later today") {
        let now = date(kyiv, 2026, 12, 22, 0, 50)
        let t = Schedule.nextDate(hour: 2, minute: 30, after: now, calendar: kyiv)
        equal(t, date(kyiv, 2026, 12, 22, 2, 30))
        expect(kyiv.isDate(t, inSameDayAs: now))
        equal(t.timeIntervalSince(now), 100 * 60)
    }
    await test("already passed: tomorrow") {
        let now = date(kyiv, 2026, 12, 22, 23, 10)
        let t = Schedule.nextDate(hour: 2, minute: 30, after: now, calendar: kyiv)
        equal(t, date(kyiv, 2026, 12, 23, 2, 30))
        expect(!kyiv.isDate(t, inSameDayAs: now))
    }
    await test("this very minute has begun: tomorrow") {
        equal(Schedule.nextDate(hour: 2, minute: 30, after: date(kyiv, 2026, 12, 22, 2, 30, 0), calendar: kyiv), date(kyiv, 2026, 12, 23, 2, 30))
        equal(Schedule.nextDate(hour: 2, minute: 30, after: date(kyiv, 2026, 12, 22, 2, 30, 20), calendar: kyiv), date(kyiv, 2026, 12, 23, 2, 30))
        equal(Schedule.nextDate(hour: 2, minute: 30, after: date(kyiv, 2026, 12, 22, 2, 29, 59), calendar: kyiv), date(kyiv, 2026, 12, 22, 2, 30))
    }
    await test("midnight, end of month and of year") {
        equal(Schedule.nextDate(hour: 0, minute: 0, after: date(kyiv, 2026, 12, 31, 23, 59, 59), calendar: kyiv), date(kyiv, 2027, 1, 1, 0, 0))
        equal(Schedule.nextDate(hour: 0, minute: 0, after: date(kyiv, 2026, 12, 22, 0, 0), calendar: kyiv), date(kyiv, 2026, 12, 23, 0, 0))
        equal(Schedule.nextDate(hour: 0, minute: 5, after: date(kyiv, 2028, 2, 28, 23, 0), calendar: kyiv), date(kyiv, 2028, 2, 29, 0, 5))
        equal(Schedule.nextDate(hour: 23, minute: 59, after: date(kyiv, 2026, 12, 22, 0, 0), calendar: kyiv), date(kyiv, 2026, 12, 22, 23, 59))
    }
    await test("clock goes forward: 03:30 does not exist") {
        // Kyiv, 28 March 2027: 03:00 becomes 04:00
        let now = date(kyiv, 2027, 3, 28, 1, 0)
        let t = Schedule.nextDate(hour: 3, minute: 30, after: now, calendar: kyiv)
        equal(t, date(kyiv, 2027, 3, 28, 4, 0))
        equal(t.timeIntervalSince(now), 2 * 3600)
        // a time after the gap is one real hour closer than the clock face suggests
        equal(Schedule.nextDate(hour: 5, minute: 0, after: now, calendar: kyiv).timeIntervalSince(now), 3 * 3600)
    }
    await test("clock goes back: 03:30 comes twice") {
        // Kyiv, 25 October 2026: 04:00 becomes 03:00
        let one = date(kyiv, 2026, 10, 25, 1, 0)
        let first = Schedule.nextDate(hour: 3, minute: 30, after: one, calendar: kyiv)
        equal(first.timeIntervalSince(one), 2.5 * 3600, "the first 03:30")
        let second = Schedule.nextDate(hour: 3, minute: 30, after: first.addingTimeInterval(60), calendar: kyiv)
        equal(second.timeIntervalSince(first), 3600, "the second 03:30 the same night")
        let next = Schedule.nextDate(hour: 3, minute: 30, after: second, calendar: kyiv)
        equal(next, date(kyiv, 2026, 10, 26, 3, 30), "then tomorrow")
    }
    await test("other time zones") {
        for zone in ["America/New_York", "Asia/Kolkata", "Pacific/Auckland", "UTC"] {
            let c = calendar(zone)
            equal(Schedule.nextDate(hour: 2, minute: 30, after: date(c, 2026, 7, 1, 1, 0), calendar: c), date(c, 2026, 7, 1, 2, 30), zone)
        }
    }
    await test("seconds count") {
        let now = date(kyiv, 2026, 12, 22, 2, 30, 20)
        equal(Schedule.nextDate(hour: 2, minute: 30, second: 21, after: now, calendar: kyiv), date(kyiv, 2026, 12, 22, 2, 30, 21))
        equal(Schedule.nextDate(hour: 2, minute: 30, second: 20, after: now, calendar: kyiv), date(kyiv, 2026, 12, 23, 2, 30, 20))
    }
    await test("limits of the custom time: from 00:00:01 to 23:59:59") {
        equal(Schedule.clamp(seconds: 0), 1)
        equal(Schedule.clamp(seconds: -5), 1)
        equal(Schedule.clamp(seconds: 86_400), 86_399)
        equal(Schedule.clamp(seconds: 5415), 5415)
    }
}
