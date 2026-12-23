// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import IOKit
import IOKit.pwr_mgt

/// Puts the Mac to sleep. No administrator password is needed: the user at the screen may do it.
enum SystemSleep {
    /// IOKit's own call; kIOReturnSuccess when macOS has accepted the request.
    static func sleepNow() -> IOReturn {
        let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
        guard port != 0 else { return kIOReturnNoDevice }
        defer { IOServiceClose(port) }
        return IOPMSleepSystem(port)
    }

    /// The spare way: /usr/bin/pmset sleepnow. Returns what the tool said.
    static func sleepWithPmset() async -> String {
        await Task.detached {
            CommandLineTool.output("/usr/bin/pmset", ["sleepnow"]).trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }

    /// Programs that forbid system sleep, for the journal.
    static func blockers() -> [String] {
        var copy: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&copy) == kIOReturnSuccess,
              let list = copy?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        var names: [String] = []
        for assertion in list.values.joined() {
            guard assertion[kIOPMAssertionTypeKey] as? String == "PreventSystemSleep",
                  (assertion[kIOPMAssertionLevelKey] as? NSNumber)?.intValue ?? 0 != 0 else { continue }
            let name = assertion["Process Name"] as? String ?? assertion[kIOPMAssertionNameKey] as? String ?? "?"
            if !names.contains(name) { names.append(name) }
        }
        return names.sorted()
    }

    static var isDisplayAsleep: Bool { CGDisplayIsAsleep(CGMainDisplayID()) != 0 }

    /// Somebody can look at the screen. With the lid closed macOS may light the built-in display for a moment
    /// to show a notification: nobody sees that.
    static var isScreenLit: Bool { !isDisplayAsleep && !isShut }

    /// The lid is closed and no other display is connected.
    static var isShut: Bool {
        guard isLidClosed else { return false }
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &ids, &count) == .success else { return true }
        return !ids.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }

    static var hasLid: Bool { state("AppleClamshellState") != nil }
    private static var isLidClosed: Bool { state("AppleClamshellState") ?? false }
    /// "pmset disablesleep" is on.
    static var isDisabled: Bool { state("SleepDisabled") ?? false }

    private static func state(_ key: String) -> Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, key as CFString, nil, 0)?.takeRetainedValue() as? Bool
    }
}

/// When the user last pressed a key or a button. macOS tells the time only, not what was pressed.
enum UserInput {
    static var secondsAgo: TimeInterval {
        let kinds: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown] + [CGEventType(rawValue: 14)].compactMap { $0 } // 14: media keys
        return kinds.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? .infinity
    }
}

/// Remembers when macOS announced sleep and waking up.
@MainActor
final class SleepWatcher {
    private(set) var sleeps = 0
    private(set) var wakes = 0
    /// Displays that lit up and unlocked screens.
    private(set) var returns = 0
    /// From the announcement of sleep until the Mac wakes up for the user; short background wakes do not count.
    private(set) var isAsleep = false
    var onSleep: (() -> Void)?
    var onWake: (() -> Void)?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init() {
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.willSleepNotification) { $0.noteSleep() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification) { $0.noteWake() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.screensDidWakeNotification) { $0.noteReturn() }
        observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked")) { $0.noteReturn() }
    }

    deinit { observers.forEach { $0.0.removeObserver($0.1) } }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor (SleepWatcher) -> Void) {
        observers.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        }))
    }

    /// Also called by the trial mode, which only pretends to sleep.
    func noteSleep() { sleeps += 1; isAsleep = true; onSleep?() }
    func noteWake() { wakes += 1; isAsleep = false; onWake?() }
    func noteReturn() { returns += 1 }
}
