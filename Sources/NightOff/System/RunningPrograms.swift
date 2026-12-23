// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

/// A program with a place in the Dock.
struct RunningProgram: Equatable {
    let pid: pid_t
    let name: String
    /// "com.apple.Safari"; empty for a program without one.
    var id = ""
}

/// Asks programs to quit the way the "Quit" command does. Nothing is ever forced: a program with
/// an unsaved document asks about it and stays open.
@MainActor
enum RunningPrograms {
    static func toQuit(_ rule: QuitRule) -> [RunningProgram] {
        let own = getpid()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated && $0.processIdentifier != own && $0.bundleIdentifier != "com.apple.finder" }
            .filter { rule.quits($0.bundleIdentifier ?? "") }
            .map { RunningProgram(pid: $0.processIdentifier, name: $0.localizedName ?? $0.bundleIdentifier ?? "PID \($0.processIdentifier)", id: $0.bundleIdentifier ?? "") }
    }

    static func quit(_ program: RunningProgram) -> Bool {
        NSRunningApplication(processIdentifier: program.pid)?.terminate() ?? false
    }

    static func isRunning(_ program: RunningProgram) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: program.pid) else { return false }
        return !app.isTerminated
    }
}
