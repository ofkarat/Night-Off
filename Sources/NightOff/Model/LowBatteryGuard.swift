// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

struct PowerReading: Equatable {
    /// Percent.
    var level: Int
    var onBattery: Bool
}

/// Decides when a low charge has to put the Mac to sleep: once per discharge.
struct LowBatteryGuard {
    enum Reaction: Equatable {
        case none
        /// Start the last minute.
        case warn
        /// The power is back or the switch is off: forget the last minute.
        case callOff
    }

    static let levels = 5...90
    /// The charge has to rise this far above the threshold before the guard works again.
    static let margin = 5

    /// It has already worked during this discharge. Kept in the settings, so that a restart does not repeat it.
    var hasWorked: Bool
    private(set) var isWarning = false

    init(hasWorked: Bool = false) { self.hasWorked = hasWorked }

    mutating func look(at reading: PowerReading, isOn: Bool, threshold: Int) -> Reaction {
        if !reading.onBattery || reading.level >= threshold + Self.margin {
            hasWorked = false
            return callOff()
        }
        guard isOn else { return callOff() }
        guard reading.level <= threshold, !hasWorked else { return .none }
        hasWorked = true
        isWarning = true
        return .warn
    }

    /// Something keeps the Mac awake again: the guard works once more.
    mutating func rearm() { if !isWarning { hasWorked = false } }

    /// The last minute is over, in one way or another.
    mutating func warningEnded() { isWarning = false }

    private mutating func callOff() -> Reaction {
        guard isWarning else { return .none }
        isWarning = false
        return .callOff
    }
}
