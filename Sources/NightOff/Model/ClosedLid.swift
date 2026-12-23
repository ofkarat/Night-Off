// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A MacBook that stays awake with its lid closed. macOS has only one way to do it: sleep is turned off for the whole Mac,
/// so it has to be allowed again in every case, and only when Night Off itself has turned it off.
@MainActor
final class ClosedLid: ObservableObject {
    /// A closed MacBook gets hot, and nobody sees that its battery runs out.
    enum Obstacle: Equatable {
        case lowCharge, heat

        static func find(_ power: PowerReading?, _ heat: ProcessInfo.ThermalState) -> Obstacle? {
            if heat == .critical { return .heat }
            return power.map { $0.onBattery && $0.level <= ClosedLid.lowCharge } == true ? .lowCharge : nil
        }
    }

    nonisolated static let lowCharge = 10

    @Published private(set) var isOn = false
    @Published private(set) var hasPermission: Bool
    @Published private(set) var obstacle: Obstacle?
    /// The mode is over.
    var onOff: (() -> Void)?
    /// It could not be turned on.
    var onRefused: (() -> Void)?

    private let control: LidControl
    /// There while Night Off has sleep turned off, so that the next launch puts it right after a crash.
    private let note: URL
    /// Sleep had been turned off by somebody else: it is not ours to allow.
    private var isForeign = false
    private var wanted = false
    private var task: Task<Void, Never>?
    private var jobs = 0

    init(control: LidControl, note: URL = AppPaths.lidFile) {
        self.control = control
        self.note = note
        hasPermission = control.hasPermission
    }

    var isShut: Bool { control.isShut }
    /// Sleep is turned off, or something is being changed right now: the app must not quit yet.
    var isBusy: Bool { isOn || jobs > 0 }

    // MARK: Commands

    /// One change at a time: the last wish wins.
    func set(_ isWanted: Bool) {
        wanted = isWanted && obstacle == nil
        if wanted != isOn || jobs > 0 { work {} }
    }

    /// Until what has begun is done.
    func settle() async { await task?.value }

    /// Low charge and heat; true when the mode has to end because of them.
    func look(_ power: PowerReading?, _ heat: ProcessInfo.ThermalState) -> Bool {
        let found = Obstacle.find(power, heat)
        if found != obstacle { obstacle = found }
        guard found != nil, wanted else { return false }
        journal(found == .heat ? J("Closed lid: the Mac is too hot, the mode is turned off") : J("Closed lid: the charge is low, the mode is turned off"))
        set(false)
        return true
    }

    /// After a crash or a power failure.
    func recover() {
        guard FileManager.default.fileExists(atPath: note.path) else { return }
        work { [self] in
            if control.isSleepDisabled {
                journal(J("Closed lid: the last time sleep was left turned off, allowing it again"))
                guard await allowSleep() else { return }
            }
            try? FileManager.default.removeItem(at: note)
        }
    }

    // MARK: Permission

    func refresh() { if hasPermission != control.hasPermission { hasPermission = control.hasPermission } }

    func allow() async -> Bool {
        let isAllowed = await control.askForPermission()
        refresh()
        journal(isAllowed ? J("Closed lid: the permission is given") : J("Closed lid: the permission is not given"))
        return isAllowed && hasPermission
    }

    func forbid() async {
        set(false)
        await settle()
        if await control.removePermission() { journal(J("Closed lid: the permission is removed")) }
        refresh()
    }

    // MARK: Inside

    private func work(_ first: @escaping @MainActor () async -> Void) {
        let before = task
        jobs += 1
        task = Task { @MainActor in
            defer { jobs -= 1 }
            await before?.value
            await first()
            while wanted != isOn {
                if wanted { await turnOn() } else { await turnOff() }
            }
        }
    }

    private func turnOn() async {
        if control.isSleepDisabled, !FileManager.default.fileExists(atPath: note.path) {
            journal(J("Closed lid: sleep is already turned off, and not by Night Off"))
            isForeign = true
            isOn = true
            return
        }
        // Written first: a crash right after the change must not leave the Mac without sleep.
        try? FileManager.default.createDirectory(at: note.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data().write(to: note, options: .atomic)
        control.startWatch(note: note)
        if await control.disableSleep(true) {
            journal(J("Closed lid: the Mac stays awake"))
            isOn = true
            return
        }
        control.stopWatch()
        if !control.isSleepDisabled { try? FileManager.default.removeItem(at: note) }
        journal(J("Closed lid: macOS has not allowed it"))
        wanted = false
        refresh()
        onRefused?()
    }

    private func turnOff() async {
        if isForeign {
            isForeign = false
        } else if await allowSleep() {
            try? FileManager.default.removeItem(at: note)
            control.stopWatch()
            journal(J("Closed lid: the Mac may sleep again"))
        }
        // Without success the child process and the note stay for another try.
        isOn = false
        onOff?()
    }

    /// The permission may be gone by now. Then the password is needed once more.
    private func allowSleep() async -> Bool {
        if await control.disableSleep(false) { return true }
        if await control.allowSleepWithPassword() { return true }
        journal(J("Closed lid: sleep could not be allowed again"))
        return false
    }
}
