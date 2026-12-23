// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// What macOS says and does about a closed lid. The trial mode and the tests replace it.
@MainActor
protocol LidControl: AnyObject {
    /// "pmset disablesleep" is on, whoever has turned it on.
    var isSleepDisabled: Bool { get }
    var hasPermission: Bool { get }
    /// The lid is closed and no other display is connected.
    var isShut: Bool { get }
    /// True when macOS has really changed it.
    func disableSleep(_ isOn: Bool) async -> Bool
    /// These three bring up the window for the administrator password.
    func askForPermission() async -> Bool
    func removePermission() async -> Bool
    func allowSleepWithPassword() async -> Bool
    /// Somebody who allows sleep again if the app disappears. "note" is the file to delete then.
    func startWatch(note: URL)
    func stopWatch()
}

/// The real thing.
@MainActor
final class MacLid: LidControl {
    private var watch: LidWatch?

    var isSleepDisabled: Bool { SystemSleep.isDisabled }
    var hasPermission: Bool { FileManager.default.fileExists(atPath: LidPermission.file) }
    var isShut: Bool { SystemSleep.isShut }

    func disableSleep(_ isOn: Bool) async -> Bool {
        let result = await Task.detached { CommandLineTool.run("/usr/bin/sudo", ["-n", LidPermission.tool] + LidPermission.arguments(isOn)) }.value
        guard result.status == 0 else {
            journal("sudo: " + result.output.trimmingCharacters(in: .whitespacesAndNewlines))
            return false
        }
        return await hasBecome(isOn)
    }

    func askForPermission() async -> Bool {
        await LidPermission.runAsAdministrator(LidPermission.installScript(uid: getuid()), prompt: L("Night Off needs permission to keep the Mac awake with the lid closed."))
    }

    func removePermission() async -> Bool {
        await LidPermission.runAsAdministrator(LidPermission.removeScript, prompt: L("Night Off removes the permission for the closed lid."))
    }

    func allowSleepWithPassword() async -> Bool {
        guard await LidPermission.runAsAdministrator(LidPermission.resetScript, prompt: L("Night Off needs to let the Mac fall asleep again.")) else { return false }
        return await hasBecome(false)
    }

    /// macOS needs a moment.
    private func hasBecome(_ isOn: Bool) async -> Bool {
        for _ in 0..<20 where isSleepDisabled != isOn { try? await Task.sleep(nanoseconds: 100_000_000) }
        return isSleepDisabled == isOn
    }

    func startWatch(note: URL) {
        stopWatch()
        watch = LidWatch(script: """
        /usr/bin/sudo -n \(LidPermission.resetScript) || exit 1
        /bin/rm -f "$1"
        lid=$(/usr/sbin/ioreg -r -k AppleClamshellState -d 1)
        case $lid in *'"AppleClamshellState" = Yes'*) ;; *) exit 0;; esac
        case $lid in *'"AppleClamshellCausesSleep" = Yes'*) \(LidPermission.tool) sleepnow;; esac
        """, arguments: [note.path])
    }

    func stopWatch() {
        watch?.dismiss()
        watch = nil
    }
}

/// The trial mode: two files stand for the setting of macOS and for the permission. The rule for sudo is really written
/// and checked by visudo, in the folder of Night Off.
@MainActor
final class TrialLid: LidControl {
    private var watch: LidWatch?
    private let folder = AppPaths.support.appendingPathComponent("Lid (dry run)", isDirectory: true)
    private var setting: URL { folder.appendingPathComponent("disablesleep") }
    private var permission: URL { folder.appendingPathComponent(LidPermission.name) }

    init() { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    var isSleepDisabled: Bool { FileManager.default.fileExists(atPath: setting.path) }
    var hasPermission: Bool { FileManager.default.fileExists(atPath: permission.path) }
    var isShut: Bool { DryRun.isLidClosed }

    func disableSleep(_ isOn: Bool) async -> Bool {
        guard hasPermission else { return false }
        change(isOn)
        return true
    }

    private func change(_ isOn: Bool) {
        journal(isOn ? J("sleep would be turned off in macOS here") : J("sleep would be allowed in macOS again here"))
        if isOn { try? Data().write(to: setting) } else { try? FileManager.default.removeItem(at: setting) }
    }

    func askForPermission() async -> Bool {
        journal(J("the administrator password would be asked for here"))
        let script = LidPermission.installScript(uid: getuid(), folder: folder.path, owner: "\(getuid()):\(getgid())")
        return await Task.detached { CommandLineTool.run("/bin/sh", ["-c", script]).status == 0 }.value
    }

    func removePermission() async -> Bool {
        journal(J("the administrator password would be asked for here"))
        try? FileManager.default.removeItem(at: permission)
        return true
    }

    func allowSleepWithPassword() async -> Bool {
        journal(J("the administrator password would be asked for here"))
        change(false)
        return true
    }

    func startWatch(note: URL) {
        stopWatch()
        watch = LidWatch(script: "/bin/rm -f \"$1\" \"$2\"; printf '%s\\n' \"$3\" >> \"$4\"",
                         arguments: [note.path, setting.path, "[" + J("trial") + "] " + J("Night Off is gone: sleep would be allowed in macOS again here"), AppPaths.logFile.path])
    }

    func stopWatch() {
        watch?.dismiss()
        watch = nil
    }
}
