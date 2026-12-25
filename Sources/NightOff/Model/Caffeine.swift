// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Keeps the Mac awake until a chosen moment or without a limit.
@MainActor
final class Caffeine: ObservableObject {
    struct Session: Equatable {
        var start: Date
        /// Nil: without a limit.
        var end: Date?

        func secondsLeft(at now: Date) -> Int? { end.map { max(0, Int(($0.timeIntervalSince(now) - 0.001).rounded(.up))) } }

        /// The part of the time that is left, from 1 to 0.
        func partLeft(at now: Date) -> Double {
            guard let end, end > start else { return 1 }
            return min(max(end.timeIntervalSince(now) / end.timeIntervalSince(start), 0), 1)
        }
    }

    @Published private(set) var session: Session?
    var isOn: Bool { session != nil }

    /// It is on from now on. Not called when only the time changes.
    var onStart: (() -> Void)?

    private let lock: WakeLock
    private let settings: Settings
    private let clock: () -> ClockSample
    private let endsByItself: Bool
    private let ender = OneShot()
    private var last: ClockSample

    /// The tests pass a clock of their own and call look() themselves.
    init(settings: Settings, lock: WakeLock, clock: @escaping () -> ClockSample = ClockSample.now, endsByItself: Bool = true) {
        self.settings = settings
        self.lock = lock
        self.clock = clock
        self.endsByItself = endsByItself
        last = clock()
    }

    // MARK: Commands

    /// Also a new time while it is on: counted from this minute. 0: without a limit.
    func start(seconds: Int) {
        if let session, session.end == nil, seconds <= 0 { return }
        let now = clock()
        last = now
        begin(Session(start: now.wall, end: seconds > 0 ? now.wall.addingTimeInterval(TimeInterval(seconds)) : nil))
    }

    func extend(by seconds: Int) {
        look()
        guard var longer = session, let end = longer.end else { return }
        longer.end = end.addingTimeInterval(TimeInterval(seconds))
        begin(longer)
    }

    func stop() {
        guard isOn else { return }
        journal(J("Caffeine is off"))
        end()
    }

    /// The display was switched on or off in the settings.
    func renew() { if let session { hold(session) } }

    /// After waking up, when the clock is moved and when the time is up.
    func look() {
        guard var current = session else { return }
        let now = clock()
        let jump = now.clockJump(since: last)
        last = now
        // "For an hour" is a real hour, whatever the clock says.
        if abs(jump) > 2 {
            current.start.addTimeInterval(jump)
            current.end?.addTimeInterval(jump)
            session = current
        }
        guard let left = current.end?.timeIntervalSince(now.wall) else { return }
        guard left > 0.05 else {
            journal(J("The time of Caffeine is up"))
            return end()
        }
        hold(current)
    }

    // MARK: Inside

    private func begin(_ new: Session) {
        let wasOn = isOn
        guard hold(new) else {
            journal(J("Caffeine could not be turned on"))
            if wasOn { end() }
            return
        }
        session = new
        if let end = new.end {
            journal(J("Caffeine is on until %@", Fmt.time(end, locale: Loc.journalLocale)))
        } else {
            journal(J("Caffeine is on without a limit"))
        }
        if !wasOn { onStart?() }
    }

    @discardableResult
    private func hold(_ session: Session) -> Bool {
        let left = session.end?.timeIntervalSince(clock().wall)
        guard lock.hold(display: settings.keepsDisplayOn, for: left) else { return false }
        if endsByItself, let left { ender.set(after: left, leeway: 0.5) { [weak self] in self?.look() } } else { ender.cancel() }
        return true
    }

    private func end() {
        ender.cancel()
        lock.release()
        session = nil
    }
}
