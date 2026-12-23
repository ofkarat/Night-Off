// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// When the time is up. Pure date arithmetic, no state.
enum Schedule {
    /// From 00:00:01 to 23:59:59.
    static let secondsRange = 1...(24 * 3600 - 1)
    /// How far ahead a date may be chosen.
    static let daysAhead = 30

    static func clamp(seconds: Int) -> Int { min(max(seconds, secondsRange.lowerBound), secondsRange.upperBound) }

    /// The nearest moment strictly after "now" when the clock shows this time; tomorrow when it has passed today.
    /// - The clock goes forward and the time does not exist that night: the first moment after the gap.
    /// - The clock goes back and the time comes twice: whichever comes first after "now".
    static func nextDate(hour: Int, minute: Int, second: Int = 0, after now: Date, calendar: Calendar) -> Date {
        let time = DateComponents(hour: hour, minute: minute, second: second)
        let candidates = [Calendar.RepeatedTimePolicy.first, .last].compactMap {
            calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime, repeatedTimePolicy: $0, direction: .forward)
        }
        return candidates.filter { $0 > now }.min() ?? now.addingTimeInterval(24 * 3600)
    }

    static func gregorian(_ zone: TimeZone = NSTimeZone.default) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }
}

/// A running timer. The end is an exact moment, never a counter of seconds.
struct ActiveTimer: Codable, Equatable {
    var start: Date
    var end: Date
    /// What the clock shows at the end and in which time zone: "at 02:30" stays 02:30 when the time zone changes.
    /// Nil for "in 30 minutes", which does not depend on the clock.
    var wall: DateComponents?
    var zone: String?
    /// What was chosen for this timer, so that it survives a crash as well.
    var actions: [NightAction]?

    /// "isExact": at a time of day, not after a while.
    init(start: Date, end: Date, isExact: Bool, actions: [NightAction]? = nil) {
        self.start = start
        self.end = end
        self.actions = actions
        if isExact { noteWall() }
    }

    var isExact: Bool { wall != nil }

    /// Whole seconds left, rounded up: the last second shows "00:01" and zero means "now".
    func secondsLeft(at now: Date) -> Int { max(0, Int((end.timeIntervalSince(now) - 0.001).rounded(.up))) }

    mutating func extend(by seconds: TimeInterval) {
        end.addTimeInterval(seconds)
        if isExact { noteWall() }
    }

    /// The clock of the Mac was moved by "jump" seconds. "In 30 minutes" still means 30 real minutes;
    /// "at 02:30" still means 02:30 on the clock.
    mutating func clockMoved(by jump: TimeInterval) {
        guard !isExact else { return }
        start.addTimeInterval(jump)
        end.addTimeInterval(jump)
    }

    /// The Mac is in another time zone now. "In 30 minutes" is the same moment; "at 02:30" is 02:30 here.
    mutating func zoneChanged(to new: TimeZone = NSTimeZone.default) {
        guard let wall, let zone, zone != new.identifier,
              let moved = Schedule.gregorian(new).date(from: wall) else { return }
        end = moved
        self.zone = new.identifier
    }

    private mutating func noteWall() {
        let here = NSTimeZone.default
        wall = Schedule.gregorian(here).dateComponents([.year, .month, .day, .hour, .minute, .second], from: end)
        zone = here.identifier
    }
}

/// Three clocks read together: they tell a sleeping Mac from a moved clock.
struct ClockSample: Equatable {
    var wall: Date
    /// Goes on while the Mac sleeps.
    var continuous: TimeInterval
    /// Stands still while the Mac sleeps.
    var uptime: TimeInterval

    static func now() -> ClockSample {
        ClockSample(wall: Date(),
                    continuous: TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9,
                    uptime: TimeInterval(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e9)
    }

    /// Seconds the Mac slept since "earlier".
    func slept(since earlier: ClockSample) -> TimeInterval {
        max(0, (continuous - earlier.continuous) - (uptime - earlier.uptime))
    }

    /// Seconds the clock was moved by since "earlier" (by hand or by the time server).
    func clockJump(since earlier: ClockSample) -> TimeInterval {
        wall.timeIntervalSince(earlier.wall) - (continuous - earlier.continuous)
    }
}

enum TimerDecision: Equatable {
    case running
    /// The moment has come: go through the night routine.
    case fire
    /// The moment passed while the Mac slept: the timer is done, the Mac must not be put to sleep again.
    case missed

    /// Being later than this means the moment was slept through or the clock was moved past it.
    static let lateLimit: TimeInterval = 20

    static func make(timer: ActiveTimer, now: Date, slept: Bool) -> TimerDecision {
        if now < timer.end { return .running }
        if slept || now.timeIntervalSince(timer.end) > lateLimit { return .missed }
        return .fire
    }
}
