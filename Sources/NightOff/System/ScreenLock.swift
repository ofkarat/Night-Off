// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import CoreGraphics

/// Locks the screen like Control-Command-Q does. login.framework is private: loaded at run time and checked.
enum ScreenLock {
    private typealias LockScreen = @convention(c) () -> Int32

    private static let lockScreen: LockScreen? = {
        let path = "/System/Library/PrivateFrameworks/login.framework/login"
        guard let handle = dlopen(path, RTLD_NOW), let symbol = dlsym(handle, "SACLockScreenImmediate") else { return nil }
        return unsafeBitCast(symbol, to: LockScreen.self)
    }()

    static var isAvailable: Bool { lockScreen != nil }

    /// The result code (0: done), nil when this macOS has no such function.
    static func lock() -> Int32? { lockScreen?() }

    static var isLocked: Bool {
        (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    // MARK: The way out when the function is not available: the password after sleep

    enum PasswordAfterSleep: Equatable { case immediately, delayed, off, unknown }

    static func passwordAfterSleep() async -> PasswordAfterSleep {
        await Task.detached { parse(CommandLineTool.output("/usr/sbin/sysadminctl", ["-screenLock", "status"])) }.value
    }

    static func parse(_ text: String) -> PasswordAfterSleep {
        let line = text.lowercased()
        if line.contains("screenlock is off") { return .off }
        if line.contains("delay is immediate") { return .immediately }
        if line.contains("delay is") { return .delayed }
        return .unknown
    }

    static func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

enum CommandLineTool {
    /// Runs a tool and returns everything it printed.
    static func output(_ path: String, _ arguments: [String]) -> String { run(path, arguments).output }

    static func run(_ path: String, _ arguments: [String]) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}
