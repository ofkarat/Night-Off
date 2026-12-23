// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Changes once a second, or once a minute while nobody can see the seconds.
@MainActor
final class Countdown: ObservableObject {
    @Published fileprivate(set) var seconds = 0
}

/// The timer itself: counts to an exact moment, survives sleep, clock changes and crashes.
@MainActor
final class SleepTimer: ObservableObject {
    enum Phase: Equatable {
        case idle
        case running
        /// The time is up: the night routine is under way.
        case finishing
    }

    /// Started by the user, or the last minute before sleep on a low charge.
    enum Kind { case user, battery }

    let kind: Kind
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var active: ActiveTimer?
    /// Whole seconds left. Apart from the rest, so that a passing second redraws the digits and the ring only.
    let countdown = Countdown()
    var secondsLeft: Int { countdown.seconds }

    /// False while the countdown is on no screen: then one look at the clock a minute is enough.
    var showsSeconds: () -> Bool = { true }
    /// True while the Mac sleeps and only its background work is under way ("dark wake").
    var isMacAsleep: () -> Bool = { false }

    /// It runs from now on.
    var onStart: (() -> Void)?
    /// Runs the night routine when the time is up; the timer is done when it returns.
    var routine: (() async -> Void)?
    /// Cancels a routine under way.
    var cancelRoutine: (() -> Void)?
    /// The moment has passed while the Mac slept.
    var onMissed: (() -> Void)?
    /// The timer is gone: cancelled, done or missed.
    var onEnd: (() -> Void)?

    /// Nil: this timer need not survive a crash.
    private let store: TimerStore?
    private let clock: () -> ClockSample
    private let ticksByItself: Bool
    private var last: ClockSample
    private let ticker = OneShot()
    private var activity: NSObjectProtocol?

    /// The tests pass a clock of their own and call tick() themselves.
    init(kind: Kind = .user, store: TimerStore? = TimerStore(), clock: @escaping () -> ClockSample = ClockSample.now, ticksByItself: Bool = true) {
        self.kind = kind
        self.store = store
        self.clock = clock
        self.ticksByItself = ticksByItself
        last = clock()
    }

    // MARK: Commands

    /// "isExact": at a time of day, not after a while.
    func start(end: Date, isExact: Bool, actions: [NightAction]? = nil) {
        guard phase == .idle else { return }
        let now = clock()
        begin(ActiveTimer(start: now.wall, end: end, isExact: isExact, actions: actions), at: now)
        store?.save(active)
        if kind == .user { journal(J("Timer started: it goes off at %@ (in %@)", Self.stamp(end), Fmt.exact(secondsLeft, locale: Loc.journalLocale))) }
    }

    func extend(minutes: Int = 15) {
        guard phase == .running, kind == .user, var timer = active else { return }
        timer.extend(by: TimeInterval(minutes * 60))
        active = timer
        store?.save(timer)
        journal(J("+%d minutes: the timer goes off at %@", minutes, Self.stamp(timer.end)))
        tick()
    }

    /// The actions were changed while the timer runs.
    func note(actions: [NightAction]) {
        guard phase == .running, var timer = active, timer.actions != actions else { return }
        timer.actions = actions
        active = timer
        store?.save(timer)
    }

    func cancel() {
        switch phase {
        case .idle: return
        case .running:
            journal(kind == .user ? J("Timer cancelled") : J("Low charge: sleep cancelled"))
            end()
        case .finishing:
            journal(J("Cancelled at the last moment"))
            cancelRoutine?()
        }
    }

    /// Goes away without a word: something else has taken over.
    func drop() {
        guard phase == .running else { return }
        end()
    }

    /// Brings back a timer left by a crash, unless its time has passed.
    func restore() {
        guard phase == .idle, var saved = store?.load() else { return }
        saved.zoneChanged()
        let now = clock()
        guard saved.end > now.wall else {
            store?.save(nil)
            journal(J("The app was closed at the set time (%@): the timer is done, nothing happens now", Self.stamp(saved.end)))
            return
        }
        begin(saved, at: now)
        store?.save(saved)
        journal(J("Timer restored after a restart: it goes off at %@", Self.stamp(saved.end)))
    }

    /// The Mac is in another time zone.
    func timeZoneChanged() {
        guard phase == .running, var timer = active else { return }
        timer.zoneChanged()
        if timer != active {
            active = timer
            store?.save(timer)
            journal(J("The time zone was changed: the timer goes off at %@", Self.stamp(timer.end)))
        }
        tick()
    }

    /// The journal always says the date when it is not today's.
    private static func stamp(_ date: Date) -> String {
        let time = Fmt.time(date, locale: Loc.journalLocale)
        guard !Calendar.current.isDateInToday(date) else { return time }
        return date.formatted(Date.FormatStyle(locale: Loc.journalLocale).day().month(.abbreviated)) + ", " + time
    }

    // MARK: Ticking

    /// Looks at the clocks and decides what to do. Called every second, after waking up and when the clock is moved.
    func tick() {
        guard phase == .running, var timer = active else { return }
        let now = clock()
        let slept = now.slept(since: last)
        let jump = now.clockJump(since: last)
        last = now
        if abs(jump) > 2 {
            timer.clockMoved(by: jump)
            if timer != active {
                active = timer
                store?.save(timer)
            }
            journal(J("The clock of the Mac was changed: the timer goes off at %@", Self.stamp(timer.end)))
        }
        if slept > 1 { journal(J("The Mac slept for %@ and woke up", Fmt.duration(Int(slept), locale: Loc.journalLocale))) }

        var decision = TimerDecision.make(timer: timer, now: now.wall, slept: slept > 1)
        if decision == .fire, isMacAsleep() { decision = .missed }
        switch decision {
        case .running:
            let left = timer.secondsLeft(at: now.wall)
            if left != secondsLeft { countdown.seconds = left }
            schedule(after: timer.end.timeIntervalSince(now.wall))
        case .missed:
            journal(J("The set time (%@) has passed while the Mac slept: the timer is done, nothing happens now", Self.stamp(timer.end)))
            onMissed?()
            end()
        case .fire:
            fire()
        }
    }

    private func begin(_ timer: ActiveTimer, at now: ClockSample) {
        last = now
        active = timer
        countdown.seconds = timer.secondsLeft(at: now.wall)
        phase = .running
        onStart?()
        schedule(after: timer.end.timeIntervalSince(now.wall))
    }

    /// The next tick comes when the number of whole seconds left changes.
    private func schedule(after left: TimeInterval) {
        guard ticksByItself else { return }
        stayAwake(left <= Self.lastMinute)
        ticker.set(after: Self.delay(left: left, seconds: showsSeconds()), leeway: 0.02) { [weak self] in self?.tick() }
    }

    /// No App Nap in the last minute and while the actions are performed. Before that the exact timer is enough.
    private func stayAwake(_ isOn: Bool) {
        if isOn, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Sleep timer")
        } else if !isOn, let running = activity {
            ProcessInfo.processInfo.endActivity(running)
            activity = nil
        }
    }

    private static let lastMinute = 60.5

    /// Until the shown number changes. The last minute always goes by seconds; warnings of a minute and longer
    /// begin on a whole minute, so ticking by minutes does not miss them.
    static func delay(left: TimeInterval, seconds: Bool) -> TimeInterval {
        let step = seconds || left <= lastMinute ? 1.0 : 60.0
        let delay = left.truncatingRemainder(dividingBy: step)
        if delay >= 0.01 { return delay }
        return left < 0.5 ? 0.02 : delay + step
    }

    private func fire() {
        ticker.cancel()
        countdown.seconds = 0
        phase = .finishing
        // From here on a crash must not bring the timer back.
        store?.save(nil)
        guard let routine else { return end() }
        Task { @MainActor in
            await routine()
            self.end()
        }
    }

    private func end() {
        ticker.cancel()
        stayAwake(false)
        store?.save(nil)
        active = nil
        countdown.seconds = 0
        phase = .idle
        onEnd?()
    }
}
