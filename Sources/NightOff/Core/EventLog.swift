// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import os

/// The journal: ~/Library/Logs/Night Off/Night Off.log, mirrored to the system log.
final class EventLog {
    static let shared = EventLog()

    private let logger = Logger(subsystem: "com.ab.nightoff", category: "events")
    private let lock = NSLock()
    private static let limit = 1_000_000
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .autoupdatingCurrent
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    func add(_ message: String) {
        logger.info("\(message, privacy: .public)")
        lock.lock()
        defer { lock.unlock() }
        let trial = DryRun.isOn ? "[" + J("trial") + "] " : ""
        let line = Data("\(formatter.string(from: Date()))  \(trial)\(message)\n".utf8)
        guard let handle = open() else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line)
    }

    /// Makes sure there is a file to show.
    func prepareFile() -> URL {
        lock.lock()
        defer { lock.unlock() }
        try? open()?.close()
        return AppPaths.logFile
    }

    private func open() -> FileHandle? {
        let fm = FileManager.default
        let url = AppPaths.logFile
        try? fm.createDirectory(at: AppPaths.logs, withIntermediateDirectories: true)
        let size = ((try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.intValue ?? 0
        if size > Self.limit {
            let old = AppPaths.logs.appendingPathComponent("Night Off (old).log")
            try? fm.removeItem(at: old)
            try? fm.moveItem(at: url, to: old)
        }
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        return try? FileHandle(forWritingTo: url)
    }
}

/// Writes a line to the journal.
func journal(_ message: String) { EventLog.shared.add(message) }
