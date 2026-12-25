// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The buttons with ready-made times, as seconds.
enum QuickButtons {
    /// "+15 min" and the others of the "Sleep" section. They add up, so minutes stand in the first row and hours in the second:
    /// any time is two or three presses away.
    static let limit = 6
    static let standard = [5, 15, 30, 60, 120, 180].map { $0 * 60 }
    /// The "Caffeine" section, each twice as long as the one before. The zero is "No limit": it can stand anywhere, but it is always there.
    static let standardCaffeine = [30, 60, 120, 240, 480, 0].map { $0 * 60 }

    /// Zeros and repetitions are not kept.
    static func clean(_ list: [Int], limit: Int) -> [Int] {
        var seen: Set<Int> = []
        return Array(list.filter { Schedule.secondsRange.contains($0) && seen.insert($0).inserted }.prefix(limit))
    }

    /// The same for Caffeine, with "No limit" where the user has put it. The lists of older versions come without it: there it was the last one.
    static func cleanCaffeine(_ list: [Int]) -> [Int] {
        var times = clean(list, limit: limit - 1)
        times.insert(0, at: clean(Array(list.prefix { $0 != 0 }), limit: limit - 1).count)
        return times
    }

    /// Three in a row.
    static func rows(_ list: [Int]) -> [[Int]] {
        stride(from: 0, to: list.count, by: 3).map { Array(list[$0..<min($0 + 3, list.count)]) }
    }
}
