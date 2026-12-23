// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Fires once and on time, also while the app rests in App Nap: there an ordinary timer may be late.
@MainActor
final class OneShot {
    private var source: DispatchSourceTimer?

    /// Replaces what was set before. "leeway": how much later it may come, so that macOS can wake up for several things at once.
    func set(after seconds: TimeInterval, leeway: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        cancel()
        let new = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        new.schedule(deadline: .now() + max(seconds, 0), leeway: .milliseconds(Int(leeway * 1000)))
        new.setEventHandler { MainActor.assumeIsolated { action() } }
        new.resume()
        source = new
    }

    func cancel() {
        source?.cancel()
        source = nil
    }

    deinit { source?.cancel() }
}
