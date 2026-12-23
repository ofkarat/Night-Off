// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import IOKit

/// Everything that happens when the time is up, strictly in order: pause, sound, programs, Bluetooth, Wi-Fi, lock, sleep.
/// Every step stands on its own: when one fails, the reason goes to the journal and the next one begins.
@MainActor
final class NightRoutine {
    struct Options {
        var actions: Set<NightAction>
        var restoresAfterWake = true
        var quits = QuitRule()
    }

    enum Outcome: Equatable {
        /// Sleep was not wanted and the rest is done.
        case done
        /// The Mac slept and the user has woken it up.
        case wokeUp
        /// The Mac did not fall asleep, or slept by itself before the steps were over.
        case interrupted
        case cancelled
    }

    private let actions: NightActions
    private let watcher: SleepWatcher
    private let restorer: Restorer
    private let clock: () -> ClockSample
    /// The tests make the waits shorter.
    private let pace: Double
    private var cancelled = false
    private(set) var isRunning = false

    init(actions: NightActions, watcher: SleepWatcher, restorer: Restorer, clock: @escaping () -> ClockSample = ClockSample.now, pace: Double = 1) {
        self.actions = actions
        self.watcher = watcher
        self.restorer = restorer
        self.clock = clock
        self.pace = pace
    }

    func cancel() { cancelled = true }

    @discardableResult
    func run(_ options: Options) async -> Outcome {
        cancelled = false
        isRunning = true
        defer { isRunning = false }
        let wanted = options.actions
        let words = NightAction.allCases.filter(wanted.contains).map(\.journalWord).joined(separator: ", ")
        journal(J("The time is up: %@", words))
        restorer.begin(returns: options.restoresAfterWake && !wanted.isDisjoint(with: [.lock, .sleep]))

        let outcome = await steps(wanted, options.quits)
        if outcome == .cancelled {
            await restorer.restoreNow()
        } else {
            restorer.wait()
        }
        journal(J("Done: the timer is off"))
        return outcome
    }

    private func steps(_ wanted: Set<NightAction>, _ quits: QuitRule) async -> Outcome {
        let began = clock()
        let sleepsBefore = watcher.sleeps
        for action in NightAction.allCases where wanted.contains(action) {
            switch action {
            case .pause: await stopPlayback()
            case .mute: silence()
            case .quitApps: await quitPrograms(quits)
            case .bluetooth: await turnOffBluetooth(alsoSilence: wanted.contains(.mute))
            case .wifi: await turnOffWiFi()
            case .lock: await lockScreen()
            case .sleep:
                let wakesBefore = watcher.wakes
                guard await fallAsleep(sleepsBefore: sleepsBefore), await wakeUp(wakesBefore: wakesBefore) else {
                    return cancelled ? .cancelled : .interrupted
                }
                return .wokeUp
            }
            if cancelled { return .cancelled }
            // The lid may be closed while the steps are under way. Then the Mac has already slept,
            // and going on would put it to sleep in the user's hands.
            if watcher.sleeps > sleepsBefore || clock().slept(since: began) > 1 {
                journal(J("The Mac has already slept by itself: the remaining steps are skipped"))
                return .interrupted
            }
        }
        return .done
    }

    // MARK: 1. Playback

    private func stopPlayback() async {
        let playing = actions.soundingApps()
        guard !playing.isEmpty else { return journal(J("1. Playback: nothing is playing, Pause is not sent")) }
        journal(J("1. Playback: %@", SoundingApp.names(playing)))
        guard actions.pause() else { return journal(J("Pause could not be sent")) }
        journal(J("Pause sent"))

        // Some players keep the sound stream open for several seconds after a pause, so there is no point in waiting long.
        var left = playing
        for _ in 0..<6 {
            await pause(0.5)
            left = actions.soundingApps()
            if left.isEmpty || cancelled { break }
        }
        if left.isEmpty {
            journal(J("Everything is silent"))
        } else if !cancelled {
            _ = actions.pause()
            journal(J("The sound stream is still open: %@. Some players close it only a few seconds after a pause; Pause sent once more", SoundingApp.names(left)))
        }
    }

    // MARK: 2. Sound

    private func silence() {
        let outputs = actions.audibleOutputs()
        guard !outputs.isEmpty else { return journal(J("2. Sound: already off")) }
        for output in outputs {
            restorer.willSilence(output)
            journal(actions.silence(output) ? J("2. Sound: off (%@)", output.name) : J("2. Sound: could not be turned off (%@)", output.name))
        }
    }

    // MARK: 3. Programs

    private func quitPrograms(_ rule: QuitRule) async {
        if !rule.chosen.isEmpty {
            let names = rule.chosen.map(\.name).joined(separator: ", ")
            journal(rule.mode == .allExcept ? J("3. Programs: all except %@", names) : J("3. Programs: only %@", names))
        }
        let programs = actions.programsToQuit(rule)
        guard !programs.isEmpty else { return journal(J("3. Programs: nothing to quit")) }
        journal(J("3. Programs: asked to quit: %@", programs.map(\.name).joined(separator: ", ")))
        var left = programs.filter { program in
            let asked = actions.quit(program)
            if !asked, actions.isRunning(program) { journal(J("%@ did not accept the request to quit", program.name)) }
            return asked
        }
        // Up to 20 seconds. Whoever asks about an unsaved document stays open.
        for _ in 0..<80 {
            left = left.filter(actions.isRunning)
            if left.isEmpty || cancelled { break }
            await pause(0.25)
        }
        if cancelled { return }
        journal(left.isEmpty ? J("All of them have quit") : J("Still open, probably because of unsaved documents: %@", left.map(\.name).joined(separator: ", ")))
    }

    // MARK: 4. Bluetooth

    private func turnOffBluetooth(alsoSilence: Bool) async {
        switch actions.bluetooth() {
        case .unavailable: return journal(J("4. Bluetooth: this macOS does not let apps turn it off"))
        case .notAllowed: return journal(J("4. Bluetooth: Night Off has no permission to use it"))
        case .off: return journal(J("4. Bluetooth: already off"))
        case .on: break
        }
        restorer.willTurnOffBluetooth()
        guard await actions.setBluetooth(false) else { return journal(J("4. Bluetooth: could not be turned off")) }
        journal(J("4. Bluetooth: off"))
        guard alsoSilence else { return }
        // The headphones are gone and the sound moves to another output, usually to the speakers.
        for _ in 0..<4 {
            await pause(0.25)
            for output in actions.audibleOutputs() {
                restorer.willSilence(output)
                journal(actions.silence(output) ? J("2. Sound: off (%@)", output.name) : J("2. Sound: could not be turned off (%@)", output.name))
            }
            if cancelled { return }
        }
    }

    // MARK: 5. Wi-Fi

    private func turnOffWiFi() async {
        let interfaces = actions.wifiInterfacesOn()
        guard !interfaces.isEmpty else { return journal(J("5. Wi-Fi: already off")) }
        for interface in interfaces {
            restorer.willTurnOffWiFi(interface)
            if let reason = await actions.setWiFi(false, interface) {
                journal(J("5. Wi-Fi (%@): could not be turned off: %@", interface, reason))
            } else {
                journal(J("5. Wi-Fi (%@): off", interface))
            }
        }
    }

    // MARK: 6. Lock

    private func lockScreen() async {
        guard let code = actions.lockScreen() else {
            return journal(J("6. Screen lock: not available in this macOS, relying on the password after sleep"))
        }
        guard code == 0 else { return journal(J("6. Screen lock: macOS refused (code %d)", Int(code))) }
        for _ in 0..<12 {
            if actions.isScreenLocked { return journal(J("6. Screen lock: the screen is locked")) }
            await pause(0.25)
        }
        journal(J("6. Screen lock: requested, but macOS did not confirm it"))
    }

    // MARK: 7. Sleep

    private func fallAsleep(sleepsBefore: Int) async -> Bool {
        let before = clock()
        let result = actions.sleepNow()
        journal(result == kIOReturnSuccess
            ? J("7. Sleep: requested")
            : J("7. Sleep: macOS refused (code %@)", String(format: "0x%08x", UInt32(bitPattern: result))))
        if await sleepBegan(sleepsBefore: sleepsBefore, since: before) {
            journal(J("Sleep has begun"))
            return true
        }
        if cancelled { return false }

        let blockers = actions.sleepBlockers()
        journal(blockers.isEmpty
            ? J("Sleep did not begin within 15 seconds; no program forbids it. Trying the spare way: pmset sleepnow")
            : J("Sleep did not begin within 15 seconds; it is forbidden by: %@. Trying the spare way: pmset sleepnow", blockers.joined(separator: ", ")))
        let second = clock()
        let answer = await actions.sleepSpareWay()
        if !answer.isEmpty { journal("pmset: " + answer) }
        if await sleepBegan(sleepsBefore: sleepsBefore, since: second) {
            journal(J("Sleep has begun"))
            return true
        }
        if !cancelled { journal(J("The Mac did not fall asleep")) }
        return false
    }

    private func sleepBegan(sleepsBefore: Int, since: ClockSample) async -> Bool {
        for _ in 0..<60 {
            if watcher.sleeps > sleepsBefore || clock().slept(since: since) > 1 { return true }
            if cancelled { return false }
            await pause(0.25)
        }
        return watcher.sleeps > sleepsBefore
    }

    // MARK: After waking up

    /// Waits until the Mac wakes up for the user (not for a short background wake).
    private func wakeUp(wakesBefore: Int) async -> Bool {
        let asleep = clock()
        var litSeconds = 0.0
        while watcher.wakes == wakesBefore {
            if cancelled { return false }
            await pause(0.2)
            let now = clock()
            // In case macOS does not announce it: the display has been on for a while after sleep…
            if now.slept(since: asleep) > 1 {
                litSeconds = actions.isScreenLit ? litSeconds + 0.2 : 0
                if litSeconds >= 10 { break }
            } else if now.uptime - asleep.uptime > 90 * pace {
                // …or the sleep was called off by macOS.
                journal(J("Sleep was announced but did not happen"))
                return false
            }
        }
        journal(J("The Mac woke up"))
        return true
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * pace * 1e9))
    }
}

private extension NightAction {
    var journalWord: String {
        switch self {
        case .pause: return J("pause")
        case .mute: return J("sound")
        case .quitApps: return J("programs")
        case .bluetooth: return "Bluetooth"
        case .wifi: return "Wi-Fi"
        case .lock: return J("lock")
        case .sleep: return J("sleep")
        }
    }
}
