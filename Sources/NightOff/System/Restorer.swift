// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Gives back what Night Off has switched off: Wi-Fi and Bluetooth as soon as the Mac wakes up with a lit screen
/// (the keyboard may be a Bluetooth one), the sound when the screen is unlocked.
/// Everything is written to disk before it is switched off, so that a crash loses nothing.
@MainActor
final class Restorer {
    struct Record: Codable, Equatable {
        var outputs: [SavedOutput] = []
        var bluetooth = false
        var wifi: [String] = []
        /// False: "Restore after waking up" is off, only a cancelled routine takes its steps back.
        var returns = true

        var isEmpty: Bool { outputs.isEmpty && !bluetooth && wifi.isEmpty }
    }

    private let actions: NightActions
    private let watcher: SleepWatcher
    private let url: URL
    private let pace: Double
    private(set) var record = Record() { didSet { if record != oldValue { save() } } }
    private var task: Task<Void, Never>?
    private var returnsBefore = 0
    private var wakesBefore = 0

    /// Everything is given back, or there is nothing more to be done now.
    var onDone: (() -> Void)?

    init(actions: NightActions, watcher: SleepWatcher, url: URL = AppPaths.switchedOffFile, pace: Double = 1) {
        self.actions = actions
        self.watcher = watcher
        self.url = url
        self.pace = pace
        returnsBefore = watcher.returns
        wakesBefore = watcher.wakes
    }

    /// While something is still to be given back, the app does not quit by itself.
    var isWaiting: Bool { task != nil }

    // MARK: Before switching off

    /// A new night begins. What the last one has left is not forgotten.
    func begin(returns: Bool) {
        task?.cancel()
        task = nil
        if record.isEmpty { record = Record(returns: returns) } else { record.returns = record.returns || returns }
        returnsBefore = watcher.returns
        wakesBefore = watcher.wakes
    }

    func willSilence(_ output: SavedOutput) {
        if !record.outputs.contains(where: { $0.uid == output.uid }) { record.outputs.append(output) }
    }

    func willTurnOffBluetooth() { record.bluetooth = true }
    func willTurnOffWiFi(_ interface: String) { if !record.wifi.contains(interface) { record.wifi.append(interface) } }

    // MARK: Afterwards

    /// The night routine is over: wait for the user.
    func wait() {
        guard !record.isEmpty else { return finish() }
        guard record.returns else {
            record = Record()
            return finish()
        }
        start(userIsBack: false)
    }

    /// The app was closed or has crashed before everything was given back.
    func restoreAfterCrash() {
        guard let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode(Record.self, from: data), !saved.isEmpty else { return }
        guard saved.returns else {
            record = Record()
            save()
            return
        }
        record = saved
        journal(J("The last time not everything was given back: doing it now"))
        start(userIsBack: true)
    }

    /// The routine was cancelled or the app quits: everything back at once.
    func restoreNow() async {
        task?.cancel()
        task = nil
        await giveBackRadios()
        giveBackSound()
        if !record.isEmpty, !record.returns { record = Record() }
        finish()
    }

    private func start(userIsBack: Bool) {
        task?.cancel()
        task = Task { @MainActor [weak self] in await self?.run(userIsBack) }
    }

    private func run(_ userIsBack: Bool) async {
        var userIsBack = userIsBack
        var soundTime = 0.0, radioFailures = 0, untilRadios = 0
        while !Task.isCancelled {
            if !userIsBack { userIsBack = seesUser }
            if userIsBack, actions.isScreenLit {
                if record.bluetooth || !record.wifi.isEmpty, untilRadios == 0 {
                    await giveBackRadios()
                    if Task.isCancelled { return }
                    // Another try in five seconds, a minute in all.
                    if record.bluetooth || !record.wifi.isEmpty { radioFailures += 1; untilRadios = 10 }
                }
                untilRadios = max(0, untilRadios - 1)
                if !actions.isScreenLocked {
                    giveBackSound()
                    soundTime += 0.5
                }
                if record.isEmpty { return finish() }
                let radiosLeft = record.bluetooth || !record.wifi.isEmpty
                // Headphones may connect a little later. What is still missing after ten minutes waits on disk for the next launch.
                if !radiosLeft || radioFailures >= 12, record.outputs.isEmpty || soundTime >= 600 {
                    journal(J("Not everything could be given back: %@. Night Off will try again when it is opened next time", leftovers))
                    return finish()
                }
            }
            await pause(0.5)
        }
    }

    /// The Mac woke up, a display lit up, the screen was unlocked, or, when it never slept, somebody is using it.
    private var seesUser: Bool {
        if watcher.wakes > wakesBefore || watcher.returns > returnsBefore { return true }
        return !watcher.isAsleep && !actions.isScreenLocked && actions.secondsSinceInput < 1
    }

    private func finish() {
        task = nil
        onDone?()
    }

    // MARK: Giving back

    private func giveBackRadios() async {
        for interface in record.wifi {
            if let reason = await actions.setWiFi(true, interface) {
                journal(J("Wi-Fi (%@) could not be turned on: %@", interface, reason))
            } else {
                record.wifi.removeAll { $0 == interface }
                journal(J("Wi-Fi (%@) is on again", interface))
            }
        }
        if record.bluetooth {
            if await actions.setBluetooth(true) {
                record.bluetooth = false
                journal(J("Bluetooth is on again"))
            } else {
                journal(J("Bluetooth could not be turned on"))
            }
        }
    }

    private func giveBackSound() {
        for output in record.outputs {
            switch actions.giveBack(output) {
            case .done:
                record.outputs.removeAll { $0.uid == output.uid }
                journal(J("The sound of \"%@\" is as it was", output.name))
            case .missing, .failed: break
            }
        }
    }

    private var leftovers: String {
        (record.wifi + (record.bluetooth ? ["Bluetooth"] : []) + record.outputs.map(\.name)).joined(separator: ", ")
    }

    // MARK: Disk

    private func save() {
        let fm = FileManager.default
        guard !record.isEmpty else {
            try? fm.removeItem(at: url)
            return
        }
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(record).write(to: url, options: .atomic)
        } catch {
            journal(J("The state to give back could not be saved: %@", error.localizedDescription))
        }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * pace * 1e9))
    }
}
