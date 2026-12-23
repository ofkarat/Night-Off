// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The buttons with ready-made times, as seconds.
enum QuickButtons {
    /// "+15 min" and the others of the "Sleep" section. They add up, so minutes stand in the first row and hours in the second:
    /// any time is two or three presses away.
    static let limit = 6
    static let standard = [5, 15, 30, 60, 120, 180].map { $0 * 60 }
    /// The "Caffeine" section, each twice as long as the one before; "No limit" comes after them.
    static let caffeineLimit = 5
    static let standardCaffeine = [30, 60, 120, 240, 480].map { $0 * 60 }

    /// Zeros and repetitions are not kept.
    static func clean(_ list: [Int], limit: Int) -> [Int] {
        var seen: Set<Int> = []
        return Array(list.filter { Schedule.secondsRange.contains($0) && seen.insert($0).inserted }.prefix(limit))
    }

    /// Three in a row.
    static func rows(_ list: [Int]) -> [[Int]] {
        stride(from: 0, to: list.count, by: 3).map { Array(list[$0..<min($0 + 3, list.count)]) }
    }
}
