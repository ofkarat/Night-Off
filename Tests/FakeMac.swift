// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import IOKit

/// A made-up Mac: records what the routine asks for instead of doing it.
@MainActor final class FakeMac: NightActions {
    struct Output { var saved: SavedOutput; var isMuted = false; var isConnected = true; var works = true }

    let watcher = SleepWatcher()
    let clock = FakeClock()
    /// The file with what is switched off, as the restorer writes it.
    let file = testRoot.appendingPathComponent("switched-off-\(UUID().uuidString).json")
    lazy var restorer = Restorer(actions: self, watcher: watcher, url: file, pace: 0.01)
    lazy var routine = NightRoutine(actions: self, watcher: watcher, restorer: restorer, clock: { [clock] in clock.sample }, pace: 0.01)

    var steps: [String] = []
    /// Called after every step with its name: the tests cancel or crash there.
    var after: ((String) -> Void)?

    var playing: [SoundingApp] = []
    var pauseWorks = true
    var outputs: [String: Output] = [:]
    /// Heard after Bluetooth is off: the headphones are gone.
    var speakersAfterBluetooth: String?
    var current: [String] = []
    var programs: [RunningProgram] = []
    var stubborn: Set<pid_t> = []
    var bluetoothState = BluetoothState.on
    var bluetoothWorks = true
    var wifi: Set<String> = ["en0"]
    var wifiReason: String?
    var lockCode: Int32? = 0
    var isScreenLocked = false
    var sleepResult = kIOReturnSuccess
    var firstWayWorks = true
    var spareWayWorks = true
    var wakesByItself = true
    var isScreenLit = true
    var secondsSinceInput: TimeInterval = .infinity

    private func note(_ step: String) { steps.append(step); after?(step) }

    func add(_ name: String, current: Bool = true) {
        outputs[name] = Output(saved: SavedOutput(uid: name, name: name, mutes: [0]))
        if current { self.current.append(name) }
    }

    func soundingApps() -> [SoundingApp] { playing }
    func pause() -> Bool {
        if pauseWorks { playing = [] }
        note("pause")
        return pauseWorks
    }
    func audibleOutputs() -> [SavedOutput] { current.compactMap { outputs[$0] }.filter { !$0.isMuted && $0.isConnected }.map(\.saved) }
    func silence(_ output: SavedOutput) -> Bool {
        let works = outputs[output.uid]?.works ?? false
        if works { outputs[output.uid]?.isMuted = true }
        note("mute " + output.name)
        return works
    }
    func giveBack(_ output: SavedOutput) -> OutputReturn {
        guard outputs[output.uid]?.isConnected == true else { return .missing }
        outputs[output.uid]?.isMuted = false
        note("unmute " + output.name)
        return .done
    }
    func programsToQuit(_ rule: QuitRule) -> [RunningProgram] { programs.filter { rule.quits($0.id) } }
    func quit(_ program: RunningProgram) -> Bool {
        if !stubborn.contains(program.pid) { programs.removeAll { $0 == program } }
        note("quit " + program.name)
        return true
    }
    func isRunning(_ program: RunningProgram) -> Bool { programs.contains(program) }
    func bluetooth() -> BluetoothState { bluetoothState }
    func setBluetooth(_ on: Bool) async -> Bool {
        if bluetoothWorks {
            bluetoothState = on ? .on : .off
            if !on, let speakers = speakersAfterBluetooth { current = [speakers] }
        }
        note(on ? "bluetooth on" : "bluetooth off")
        return bluetoothWorks
    }
    func wifiInterfacesOn() -> [String] { wifi.sorted() }
    func setWiFi(_ on: Bool, _ interface: String) async -> String? {
        if wifiReason == nil { if on { wifi.insert(interface) } else { wifi.remove(interface) } }
        note(on ? "wifi on" : "wifi off")
        return wifiReason
    }
    func lockScreen() -> Int32? {
        if lockCode == 0 { isScreenLocked = true }
        note("lock")
        return lockCode
    }
    func sleepNow() -> IOReturn {
        if firstWayWorks { fallAsleep() }
        note("sleep")
        return sleepResult
    }
    func sleepSpareWay() async -> String {
        if spareWayWorks { fallAsleep() }
        note("spare")
        return "Sleeping now..."
    }
    func sleepBlockers() -> [String] { ["Some App"] }

    private func fallAsleep() {
        isScreenLit = false
        watcher.noteSleep()
        clock.sleep(8 * 3600)
        guard wakesByItself else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { MainActor.assumeIsolated { self.wake() } }
    }

    func wake() {
        isScreenLit = true
        watcher.noteWake()
    }

    func unlock() {
        isScreenLocked = false
        watcher.noteReturn()
    }

    @discardableResult
    func run(_ actions: Set<NightAction> = [.pause, .lock, .sleep], restores: Bool = true, quits: QuitRule = QuitRule()) async -> NightRoutine.Outcome {
        await routine.run(.init(actions: actions, restoresAfterWake: restores, quits: quits))
    }

    /// Everything on, with headphones on and two programs open.
    static func busy() -> FakeMac {
        let mac = FakeMac()
        mac.playing = [SoundingApp(pid: 1, name: "Player")]
        mac.add("Headphones")
        mac.add("Speakers", current: false)
        mac.speakersAfterBluetooth = "Speakers"
        mac.programs = [RunningProgram(pid: 10, name: "Notes", id: "com.apple.Notes"), RunningProgram(pid: 11, name: "Music", id: "com.apple.Music")]
        return mac
    }
}

/// Waits until something becomes true, two seconds at most.
@MainActor func until(_ seconds: Int = 2, _ condition: () -> Bool) async -> Bool {
    for _ in 0..<seconds * 200 {
        if condition() { return true }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    return condition()
}
