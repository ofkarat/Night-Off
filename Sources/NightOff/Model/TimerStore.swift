// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Keeps the running timer on disk, so that it survives a crash.
struct TimerStore {
    var url: URL = AppPaths.timerFile

    func save(_ timer: ActiveTimer?) {
        let fm = FileManager.default
        guard let timer else {
            try? fm.removeItem(at: url)
            return
        }
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(timer).write(to: url, options: .atomic)
        } catch {
            journal(J("The timer could not be saved: %@", error.localizedDescription))
        }
    }

    func load() -> ActiveTimer? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ActiveTimer.self, from: data)
    }
}
