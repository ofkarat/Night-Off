// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// After waking up nothing may start to play by itself. Works in the background and stops
/// as soon as the user turns playback on.
@MainActor
final class QuietWatch {
    private let actions: NightActions
    private let clock: () -> ClockSample
    private let pace: Double
    private var task: Task<Void, Never>?

    /// How long to watch after the screen is unlocked, and at most.
    private static let afterUnlock = 8.0, longest = 300.0

    init(actions: NightActions, clock: @escaping () -> ClockSample = ClockSample.now, pace: Double = 1) {
        self.actions = actions
        self.clock = clock
        self.pace = pace
    }

    var isWatching: Bool { task != nil }

    func start() {
        stop()
        task = Task { @MainActor [weak self] in
            await self?.watch()
            guard let self, !Task.isCancelled else { return }
            self.task = nil
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func watch() async {
        let woke = clock().uptime
        var unlocked: TimeInterval?
        var silenced: Set<String> = []
        var untilPause = 0
        while !Task.isCancelled {
            let now = clock().uptime
            if unlocked == nil, !actions.isScreenLocked { unlocked = now }
            let playing = actions.soundingApps()
            if playing.isEmpty {
                untilPause = 0
            } else if isUsers(playing, now: now, unlocked: unlocked, silenced: untilPause == 0 ? silenced : []) {
                return journal(J("Playback was turned on by the user (%@): Night Off no longer watches it", SoundingApp.names(playing)))
            } else if untilPause == 0 {
                let sent = actions.pause()
                journal(sent ? J("Sound after waking up (%@): Pause sent again", SoundingApp.names(playing)) : J("Pause could not be sent"))
                silenced.formUnion(playing.map(\.name))
                // A player may close its stream only a few seconds after the pause.
                untilPause = 8
            } else {
                untilPause -= 1
                if untilPause == 0 { silenced = [] }
            }
            if let unlocked, now - unlocked >= Self.afterUnlock { return }
            if now - woke >= Self.longest { return }
            await pause(0.5)
        }
    }

    /// A click or a key after the screen was unlocked, or a player that had fallen silent and plays again.
    private func isUsers(_ playing: [SoundingApp], now: TimeInterval, unlocked: TimeInterval?, silenced: Set<String>) -> Bool {
        if playing.contains(where: { silenced.contains($0.name) }) { return true }
        guard let unlocked else { return false }
        return actions.secondsSinceInput < now - unlocked
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * pace * 1e9))
    }
}

extension SoundingApp {
    /// Every name once: "Safari, IINA".
    static func names(_ apps: [SoundingApp]) -> String {
        var seen: [String] = []
        for app in apps where !seen.contains(app.name) { seen.append(app.name) }
        return seen.joined(separator: ", ")
    }
}
