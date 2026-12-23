// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A MacBook whose setting, permission and lid the tests control.
@MainActor private final class FakeLid: LidControl {
    var isSleepDisabled = false
    var hasPermission = true
    var isShut = false
    var agrees = true
    var isWatched = false
    var steps: [String] = []

    func disableSleep(_ isOn: Bool) async -> Bool {
        await Task.yield()
        steps.append(isOn ? "1" : "0")
        guard hasPermission else { return false }
        isSleepDisabled = isOn
        return true
    }
    func askForPermission() async -> Bool { steps.append("password"); if agrees { hasPermission = true }; return agrees }
    func removePermission() async -> Bool { steps.append("password"); if agrees { hasPermission = false }; return agrees }
    func allowSleepWithPassword() async -> Bool { steps.append("password"); if agrees { isSleepDisabled = false }; return agrees }
    func startWatch(note: URL) { isWatched = true; steps.append("watch") }
    func stopWatch() { isWatched = false }
}

@MainActor func closedLidTests() async {
    let note = testRoot.appendingPathComponent("lid-note")
    func hasNote() -> Bool { FileManager.default.fileExists(atPath: note.path) }
    func rig() -> (ClosedLid, FakeLid) {
        try? FileManager.default.removeItem(at: note)
        let mac = FakeLid()
        return (ClosedLid(control: mac, note: note), mac)
    }

    await test("sleep is turned off and always allowed again") {
        let (lid, mac) = rig()
        var offs = 0
        lid.onOff = { offs += 1 }
        lid.set(true); await lid.settle()
        expect(lid.isOn && mac.isSleepDisabled && mac.isWatched && hasNote())
        equal(mac.steps, ["watch", "1"], "somebody watches before anything is changed")
        lid.set(false)
        expect(lid.isBusy, "the app must wait with quitting")
        await lid.settle()
        expect(!lid.isOn && !lid.isBusy && !mac.isSleepDisabled && !mac.isWatched && !hasNote()); equal(offs, 1)
        lid.set(false)
        expect(!lid.isBusy, "nothing to do")
    }
    await test("pressed quickly several times: the last wish wins") {
        let (lid, mac) = rig()
        for isOn in [true, false, true, false, true] { lid.set(isOn) }
        await lid.settle()
        expect(lid.isOn && mac.isSleepDisabled)
        for isOn in [false, true, false] { lid.set(isOn) }
        await lid.settle()
        expect(!lid.isOn && !mac.isSleepDisabled && !hasNote())
    }
    await test("sleep was turned off before Night Off: it is left alone") {
        let (lid, mac) = rig()
        mac.isSleepDisabled = true
        lid.set(true); await lid.settle()
        expect(lid.isOn && !hasNote())
        lid.set(false); await lid.settle()
        expect(!lid.isOn && mac.isSleepDisabled); equal(mac.steps, [])
        lid.recover(); await lid.settle()
        expect(mac.isSleepDisabled, "the next launch does not touch it either")
    }
    await test("after a crash the next launch allows sleep again") {
        let (_, mac) = rig()
        try Data().write(to: note)
        mac.isSleepDisabled = true
        let next = ClosedLid(control: mac, note: note)
        next.recover(); await next.settle()
        expect(!mac.isSleepDisabled && !hasNote()); equal(mac.steps, ["0"])
    }
    await test("the permission is gone: it says so, and the setting of macOS is still put right") {
        let (lid, mac) = rig()
        mac.hasPermission = false
        var refused = 0
        lid.onRefused = { refused += 1 }
        lid.set(true); await lid.settle()
        expect(!lid.isOn && !lid.hasPermission && !mac.isWatched && !hasNote()); equal(refused, 1)
        mac.hasPermission = true
        lid.set(true); await lid.settle()
        mac.hasPermission = false
        lid.set(false); await lid.settle()
        expect(!mac.isSleepDisabled && !hasNote()); equal(mac.steps.last, "password")
    }
    await test("sleep could not be allowed: the note and the watcher stay for another try") {
        let (lid, mac) = rig()
        lid.set(true); await lid.settle()
        mac.hasPermission = false; mac.agrees = false
        lid.set(false); await lid.settle()
        expect(!lid.isOn && mac.isSleepDisabled && mac.isWatched && hasNote())
        mac.hasPermission = true
        let next = ClosedLid(control: mac, note: note)
        next.recover(); await next.settle()
        expect(!mac.isSleepDisabled && !hasNote())
    }
    await test("a refusal of the password changes nothing") {
        let (lid, mac) = rig()
        mac.hasPermission = false; mac.agrees = false
        lid.refresh()
        expect(await lid.allow() == false); expect(!lid.hasPermission); equal(mac.steps, ["password"])
        mac.agrees = true
        expect(await lid.allow()); expect(lid.hasPermission)
        lid.set(true); await lid.settle()
        await lid.forbid()
        expect(!lid.hasPermission && !lid.isOn && !mac.isSleepDisabled)
    }
    await test("a low charge and heat end it and do not let it begin") {
        func on(_ level: Int) -> PowerReading { PowerReading(level: level, onBattery: true) }
        for (power, heat, isEnd) in [(on(11), ProcessInfo.ThermalState.serious, false), (on(10), .nominal, true), (PowerReading(level: 3, onBattery: false), .nominal, false),
                                     (on(90), .critical, true), (nil, .critical, true), (nil, .fair, false)] as [(PowerReading?, ProcessInfo.ThermalState, Bool)] {
            let (lid, mac) = rig()
            lid.set(true); await lid.settle()
            equal(lid.look(power, heat), isEnd); await lid.settle()
            equal(lid.isOn, !isEnd); equal(mac.isSleepDisabled, !isEnd)
            lid.set(true); await lid.settle()
            equal(lid.isOn, !isEnd, "not again while it lasts")
            equal(lid.look(power, heat), false, "said once")
            lid.set(false); await lid.settle()
        }
    }
    await test("the rule for sudo: this user, two commands, nothing else") {
        equal(LidPermission.rule(uid: 501), "#501 ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1")
        equal(LidPermission.file, "/etc/sudoers.d/night-off")
        equal(LidPermission.resetScript, "/usr/bin/pmset -a disablesleep 0"); equal(LidPermission.removeScript, "/bin/rm -f /etc/sudoers.d/night-off")
    }
    await test("the rule is installed only after visudo has checked it") {
        let folder = testRoot.appendingPathComponent("sudoers it's", isDirectory: true), file = folder.appendingPathComponent("night-off")
        let owner = "\(getuid()):\(getgid())"
        func files() -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }
        let script = LidPermission.installScript(uid: getuid(), folder: folder.path, owner: owner)
        equal(CommandLineTool.run("/bin/sh", ["-c", script]).status, 0)
        let text = try String(contentsOf: file, encoding: .utf8)
        equal(text.components(separatedBy: "\n").filter { !$0.isEmpty && !$0.hasPrefix("# ") }, [LidPermission.rule(uid: getuid())])
        equal(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int, 0o440)
        equal(files(), ["night-off"], "no draft is left")
        equal(CommandLineTool.run("/usr/sbin/visudo", ["-cf", file.path]).status, 0)
        // A broken rule never gets into the folder, and the right one stays.
        let broken = script.replacingOccurrences(of: "NOPASSWD:", with: "NOPASSWD")
        expect(broken != script && CommandLineTool.run("/bin/sh", ["-c", broken]).status != 0)
        equal(files(), ["night-off"]); equal(try String(contentsOf: file, encoding: .utf8), text)
        try FileManager.default.removeItem(at: file)
        expect(CommandLineTool.run("/bin/sh", ["-c", broken]).status != 0); equal(files(), [])
    }
    await test("the app is gone: the small child process does its work, and only then") {
        let mark = testRoot.appendingPathComponent("watch mark"), script = "echo \"$2\" > \"$1\""
        func isThere() -> Bool { FileManager.default.fileExists(atPath: mark.path) }
        let quiet = LidWatch(script: script, arguments: [mark.path, "gone"])
        expect(quiet != nil)
        try await Task.sleep(nanoseconds: 200_000_000)
        expect(!isThere(), "the app is alive")
        quiet?.dismiss()
        try await Task.sleep(nanoseconds: 300_000_000)
        expect(!isThere(), "everything is as it was")
        // Another child process must not keep the channel open.
        let other = Process()
        other.executableURL = URL(fileURLWithPath: "/bin/sleep"); other.arguments = ["5"]
        let watch = LidWatch(script: script, arguments: [mark.path, "gone"])
        try other.run()
        watch?.hangUp()
        expect(await until(3) { isThere() }, "nobody noticed")
        other.terminate()
        equal((try? String(contentsOf: mark, encoding: .utf8)) ?? "", "gone\n")
    }
}
