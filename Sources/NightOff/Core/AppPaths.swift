// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// NIGHTOFF_DRY_RUN=1: every step runs, but instead of touching the Mac the log says what would have happened.
enum DryRun {
    private static let environment = ProcessInfo.processInfo.environment
    static let isOn = environment["NIGHTOFF_DRY_RUN"] == "1"

    /// Only with NIGHTOFF_DRY_RUN=1: Pause may be sent only while nothing but these processes plays sound.
    /// Keeps the automatic checks from pausing what the user is watching.
    static let allowedPlayers: Set<pid_t>? = {
        guard isOn, let list = environment["NIGHTOFF_TEST_PIDS"] else { return nil }
        return Set(list.split(separator: ",").compactMap { pid_t($0) })
    }()

    /// The automatic checks work behind the user's back: no window takes the focus.
    static let staysInBackground = allowedPlayers != nil

    /// Only with NIGHTOFF_DRY_RUN=1: a stand-in for /Applications.
    static let applicationsFolder: URL? = isOn ? environment["NIGHTOFF_TEST_APPLICATIONS"].map { URL(fileURLWithPath: $0, isDirectory: true) } : nil

    /// Only with NIGHTOFF_DRY_RUN=1: a file with a made-up charge, "8 battery" or "50 power".
    static let batteryFile: URL? = isOn ? environment["NIGHTOFF_TEST_BATTERY"].map { URL(fileURLWithPath: $0) } : nil

    /// Only with NIGHTOFF_DRY_RUN=1: an answer about a new version that does not come from GitHub.
    static let updates: URL? = isOn ? environment["NIGHTOFF_TEST_UPDATES"].flatMap(URL.init(string:)) : nil

    /// Only with NIGHTOFF_DRY_RUN=1: behaves as if the lid were closed.
    static let isLidClosed = isOn && environment["NIGHTOFF_TEST_LID"] == "closed"

    /// Only with NIGHTOFF_DRY_RUN=1: behaves as if macOS had opened the app at login.
    static let opensAtLogin = isOn && environment["NIGHTOFF_TEST_LOGIN"] == "1"
}

/// Where Night Off keeps its own files. The tests point "root" at a temporary folder.
enum AppPaths {
    static var root: URL?

    /// The trial mode has settings of its own, so a trial never changes the real ones.
    static var defaults: UserDefaults = DryRun.isOn ? (UserDefaults(suiteName: "com.ab.nightoff.dryrun") ?? .standard) : .standard

    static var logs: URL {
        if let root { return root.appendingPathComponent("Logs", isDirectory: true) }
        return FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/Night Off", isDirectory: true)
    }

    static var logFile: URL { logs.appendingPathComponent("Night Off.log") }

    static var support: URL {
        if let root { return root.appendingPathComponent("Support", isDirectory: true) }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Night Off", isDirectory: true)
    }

    /// A timer left by a trial run must never come back as a real one: it has a file of its own.
    static var timerFile: URL { support.appendingPathComponent(DryRun.isOn ? "Timer (dry run).json" : "Timer.json") }
    /// What Night Off has switched off and still has to switch back on.
    static var switchedOffFile: URL { support.appendingPathComponent(DryRun.isOn ? "Switched off (dry run).json" : "Switched off.json") }
    /// There while sleep is turned off in macOS because of the closed lid.
    static var lidFile: URL { support.appendingPathComponent(DryRun.isOn ? "Sleep is off (dry run)" : "Sleep is off") }
    static var lockFile: URL { support.appendingPathComponent(DryRun.isOn ? "Night Off (dry run).lock" : "Night Off.lock") }
}
