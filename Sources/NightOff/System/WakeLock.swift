// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac from falling asleep on its own. The user can still put it to sleep.
@MainActor
protocol WakeLock: AnyObject {
    /// Replaces what was held before. Nil: without a limit. False: macOS has refused.
    func hold(display: Bool, for seconds: TimeInterval?) -> Bool
    func release()
}

/// Power assertions of macOS. Each one has a time limit of its own, so macOS drops it even when nobody is there to do it.
@MainActor
final class PowerAssertions: WakeLock {
    static let name = "Night Off: Caffeine"
    private var held: [IOPMAssertionID] = []

    func hold(display: Bool, for seconds: TimeInterval?) -> Bool {
        let old = held
        let kinds = [kIOPMAssertPreventUserIdleSystemSleep] + (display ? [kIOPMAssertPreventUserIdleDisplaySleep] : [])
        held = kinds.compactMap { Self.create($0, seconds) }
        // Only now: there is no moment without any.
        old.forEach { IOPMAssertionRelease($0) }
        guard held.count == kinds.count else {
            release()
            return false
        }
        return true
    }

    func release() {
        held.forEach { IOPMAssertionRelease($0) }
        held = []
    }

    private static func create(_ kind: String, _ seconds: TimeInterval?) -> IOPMAssertionID? {
        var description: [String: Any] = [
            kIOPMAssertionTypeKey: kind, kIOPMAssertionNameKey: name, kIOPMAssertionLevelKey: kIOPMAssertionLevelOn,
        ]
        if let seconds {
            description[kIOPMAssertionTimeoutKey] = max(seconds, 1)
            description[kIOPMAssertionTimeoutActionKey] = kIOPMAssertionTimeoutActionRelease
        }
        var id = IOPMAssertionID(kIOPMNullAssertionID)
        return IOPMAssertionCreateWithProperties(description as CFDictionary, &id) == kIOReturnSuccess ? id : nil
    }
}

/// The trial mode: only the journal says what would have happened.
@MainActor
final class TrialWakeLock: WakeLock {
    private var isHeld = false

    func hold(display: Bool, for seconds: TimeInterval?) -> Bool {
        journal(display ? J("the Mac and its display would be kept awake here") : J("the Mac would be kept awake here"))
        isHeld = true
        return true
    }

    func release() {
        if isHeld { journal(J("the Mac would be allowed to fall asleep again here")) }
        isHeld = false
    }
}
