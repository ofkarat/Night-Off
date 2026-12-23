// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import IOKit

/// What the night routine does to the Mac. The trial mode and the tests replace the dangerous parts.
@MainActor
protocol NightActions {
    // 1. Playback
    func soundingApps() -> [SoundingApp]
    func pause() -> Bool
    // 2. Sound
    func audibleOutputs() -> [SavedOutput]
    func silence(_ output: SavedOutput) -> Bool
    func giveBack(_ output: SavedOutput) -> OutputReturn
    // 3. Programs
    func programsToQuit(_ rule: QuitRule) -> [RunningProgram]
    func quit(_ program: RunningProgram) -> Bool
    func isRunning(_ program: RunningProgram) -> Bool
    // 4. Bluetooth
    func bluetooth() -> BluetoothState
    /// True when Bluetooth has really changed its state.
    func setBluetooth(_ on: Bool) async -> Bool
    // 5. Wi-Fi
    func wifiInterfacesOn() -> [String]
    /// Nil when done, otherwise the reason of the failure.
    func setWiFi(_ on: Bool, _ interface: String) async -> String?
    // 6. Lock
    /// The result code (0: done), nil when this macOS cannot do it.
    func lockScreen() -> Int32?
    var isScreenLocked: Bool { get }
    // 7. Sleep
    func sleepNow() -> IOReturn
    func sleepSpareWay() async -> String
    func sleepBlockers() -> [String]
    // After waking up
    var isScreenLit: Bool { get }
    var secondsSinceInput: TimeInterval { get }
}

enum BluetoothState: Equatable { case on, off, unavailable, notAllowed }

/// The real thing.
@MainActor
struct LiveActions: NightActions {
    func soundingApps() -> [SoundingApp] { AudioActivity.soundingApps() }
    func pause() -> Bool { PlaybackControl.pause() }
    func audibleOutputs() -> [SavedOutput] { AudioOutputs.audible() }
    func silence(_ output: SavedOutput) -> Bool { AudioOutputs.silence(output) }
    func giveBack(_ output: SavedOutput) -> OutputReturn { AudioOutputs.giveBack(output) }
    func programsToQuit(_ rule: QuitRule) -> [RunningProgram] { RunningPrograms.toQuit(rule) }
    func quit(_ program: RunningProgram) -> Bool { RunningPrograms.quit(program) }
    func isRunning(_ program: RunningProgram) -> Bool { RunningPrograms.isRunning(program) }
    func bluetooth() -> BluetoothState {
        guard BluetoothPower.isAvailable else { return .unavailable }
        // Asking even for the state would bring up the question about the permission.
        guard BluetoothPower.isAllowed else { return .notAllowed }
        return BluetoothPower.isOn == true ? .on : .off
    }
    func setBluetooth(_ on: Bool) async -> Bool { await BluetoothPower.set(on) }
    func wifiInterfacesOn() -> [String] { WiFiPower.switchedOn() }
    func setWiFi(_ on: Bool, _ interface: String) async -> String? { await WiFiPower.set(on, interface) }
    func lockScreen() -> Int32? { ScreenLock.lock() }
    var isScreenLocked: Bool { ScreenLock.isLocked }
    func sleepNow() -> IOReturn { SystemSleep.sleepNow() }
    func sleepSpareWay() async -> String { await SystemSleep.sleepWithPmset() }
    func sleepBlockers() -> [String] { SystemSleep.blockers() }
    var isScreenLit: Bool { SystemSleep.isScreenLit }
    var secondsSinceInput: TimeInterval { UserInput.secondsAgo }
}

/// NIGHTOFF_DRY_RUN=1: playback is really paused, everything else only goes to the journal.
@MainActor
final class TrialActions: NightActions {
    private let watcher: SleepWatcher
    private var isLocked = false
    private var isLit = true
    private var silenced: Set<String> = []

    init(watcher: SleepWatcher) { self.watcher = watcher }

    func soundingApps() -> [SoundingApp] { AudioActivity.soundingApps() }

    func pause() -> Bool {
        if let allowed = DryRun.allowedPlayers, let other = soundingApps().first(where: { !allowed.contains($0.pid) }) {
            journal(J("A program that is not part of the check is playing (%@): Pause is not sent", other.name))
            return false
        }
        return PlaybackControl.pause()
    }

    func audibleOutputs() -> [SavedOutput] { AudioOutputs.audible().filter { !silenced.contains($0.uid) } }
    func silence(_ output: SavedOutput) -> Bool {
        journal(J("the output \"%@\" would be silenced here", output.name))
        silenced.insert(output.uid)
        return true
    }
    func giveBack(_ output: SavedOutput) -> OutputReturn {
        journal(J("the output \"%@\" would be given its sound back here", output.name))
        silenced.remove(output.uid)
        return .done
    }
    func programsToQuit(_ rule: QuitRule) -> [RunningProgram] { RunningPrograms.toQuit(rule) }
    func quit(_ program: RunningProgram) -> Bool { journal(J("%@ would be asked to quit here", program.name)); return true }
    func isRunning(_ program: RunningProgram) -> Bool { false }
    func bluetooth() -> BluetoothState { BluetoothPower.isAvailable ? .on : .unavailable }
    func setBluetooth(_ on: Bool) async -> Bool { journal(on ? J("Bluetooth would be turned on here") : J("Bluetooth would be turned off here")); return true }
    func wifiInterfacesOn() -> [String] { WiFiPower.switchedOn() }
    func setWiFi(_ on: Bool, _ interface: String) async -> String? {
        journal(on ? J("Wi-Fi (%@) would be turned on here", interface) : J("Wi-Fi (%@) would be turned off here", interface))
        return nil
    }

    func lockScreen() -> Int32? {
        journal(J("the screen would be locked here"))
        isLocked = true
        comeBack(after: 5)
        return 0
    }

    var isScreenLocked: Bool { isLocked }

    func sleepNow() -> IOReturn {
        journal(J("the Mac would fall asleep here"))
        isLit = false
        watcher.noteSleep()
        // "Wakes up" three seconds later.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
            MainActor.assumeIsolated {
                isLit = true
                watcher.noteWake()
                comeBack(after: 2)
            }
        }
        return kIOReturnSuccess
    }

    /// "Unlocks" the screen.
    private func comeBack(after seconds: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [self] in
            MainActor.assumeIsolated {
                guard isLit, isLocked else { return }
                isLocked = false
                journal(J("the screen would be unlocked by the user here"))
                watcher.noteReturn()
            }
        }
    }

    func sleepSpareWay() async -> String { "" }
    func sleepBlockers() -> [String] { [] }
    var isScreenLit: Bool { isLit }
    var secondsSinceInput: TimeInterval { .infinity }
}
