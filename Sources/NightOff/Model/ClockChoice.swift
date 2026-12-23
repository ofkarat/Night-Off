// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The moment chosen in the "Sleep" section. Until something is changed it goes along with the clock.
struct ClockChoice: Equatable {
    struct Time: Equatable {
        var hour: Int
        var minute: Int
        var second: Int

        init(hour: Int, minute: Int, second: Int = 0) {
            self.hour = hour
            self.minute = minute
            self.second = second
        }

        init(_ date: Date, _ calendar: Calendar) {
            let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
            self.init(hour: parts.hour ?? 0, minute: parts.minute ?? 0, second: parts.second ?? 0)
        }
    }

    struct Result: Equatable {
        var date: Date
        /// The date was chosen by the user and the moment is already behind.
        var hasPassed = false
    }

    private(set) var time: Time?
    private(set) var day: DateComponents?
    /// The date was chosen by the user, not worked out from the time.
    private(set) var isDayChosen = false
    /// The moment reached with "+15 min": on the night the clock goes back a time of day alone could mean two moments.
    private var exact: Date?

    /// Nothing is chosen yet: the fields show the current date and time.
    var isLive: Bool { time == nil }

    func result(now: Date, calendar: Calendar) -> Result {
        guard let time else { return Result(date: now) }
        if let exact, isDayChosen || exact > now { return Result(date: exact, hasPassed: exact <= now) }
        if let day, let date = Self.date(day, time, calendar), isDayChosen || date > now {
            return Result(date: date, hasPassed: date <= now)
        }
        return Result(date: Schedule.nextDate(hour: time.hour, minute: time.minute, second: time.second, after: now, calendar: calendar))
    }

    func shownTime(now: Date, calendar: Calendar) -> Time { time ?? Time(now, calendar) }

    // MARK: Changes

    mutating func setTime(_ new: Time) {
        time = new
        exact = nil
    }

    mutating func setDay(_ date: Date, now: Date, calendar: Calendar) {
        if time == nil {
            // Leaving the running clock: nobody wants its seconds.
            let current = Time(now, calendar)
            time = Time(hour: current.hour, minute: current.minute)
        }
        day = Self.dayParts(date, calendar)
        isDayChosen = true
        exact = nil
    }

    func canMove(days: Int, now: Date, calendar: Calendar) -> Bool { moved(days: days, now: now, calendar: calendar) != nil }

    mutating func move(days: Int, now: Date, calendar: Calendar) {
        guard let day = moved(days: days, now: now, calendar: calendar) else { return }
        setDay(day, now: now, calendar: calendar)
    }

    private func moved(days: Int, now: Date, calendar: Calendar) -> Date? {
        let shown = calendar.startOfDay(for: result(now: now, calendar: calendar).date)
        guard let day = calendar.date(byAdding: .day, value: days, to: shown), Self.isAllowed(day, now: now, calendar: calendar) else { return nil }
        return day
    }

    func canAdd(_ seconds: Int, now: Date, calendar: Calendar) -> Bool {
        Self.isAllowed(result(now: now, calendar: calendar).date.addingTimeInterval(TimeInterval(seconds)), now: now, calendar: calendar)
    }

    /// Adds to the chosen moment; past midnight the date changes by itself.
    mutating func add(_ seconds: Int, now: Date, calendar: Calendar) {
        guard canAdd(seconds, now: now, calendar: calendar) else { return }
        // Whole seconds: the fields show nothing finer.
        let base = Date(timeIntervalSinceReferenceDate: result(now: now, calendar: calendar).date.timeIntervalSinceReferenceDate.rounded(.down))
        let target = base.addingTimeInterval(TimeInterval(seconds))
        time = Time(target, calendar)
        day = Self.dayParts(target, calendar)
        exact = target
    }

    mutating func reset() { self = ClockChoice() }

    // MARK: Days

    /// From today to 30 days ahead.
    static func isAllowed(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        let today = calendar.startOfDay(for: now), day = calendar.startOfDay(for: date)
        guard let last = calendar.date(byAdding: .day, value: Schedule.daysAhead, to: today) else { return false }
        return day >= today && day <= calendar.startOfDay(for: last)
    }

    private static func dayParts(_ date: Date, _ calendar: Calendar) -> DateComponents {
        calendar.dateComponents([.era, .year, .month, .day], from: date)
    }

    private static func date(_ day: DateComponents, _ time: Time, _ calendar: Calendar) -> Date? {
        guard let start = calendar.date(from: day) else { return nil }
        let midnight = calendar.startOfDay(for: start)
        if time == Time(midnight, calendar) { return midnight }
        // Through the calendar, so that a time inside the spring gap becomes the first moment after it.
        return calendar.nextDate(after: midnight, matching: DateComponents(hour: time.hour, minute: time.minute, second: time.second),
                                 matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
    }
}
