// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The sign of Night Off in the menu bar. While Caffeine is on, a cup stands there instead.
enum MenuBarSign: String, CaseIterable {
    /// The moon of the logo.
    case logo
    case crescent, stars, zzz, bed

    /// Nil: drawn by the app itself.
    var symbol: String? {
        switch self {
        case .logo: return nil
        case .crescent: return "moon.fill"
        case .stars: return "moon.stars.fill"
        case .zzz: return "zzz"
        case .bed: return "bed.double.fill"
        }
    }
}

/// How the time left is written next to the sign.
enum MenuBarTime: String, CaseIterable {
    /// "1 h 24 min", "1:24", nothing.
    case words, digits, none

    /// "bySeconds": the last minute is counted by seconds.
    func text(_ seconds: Int, bySeconds: Bool = true) -> String {
        switch self {
        case .words: return Fmt.menuBar(seconds, bySeconds: bySeconds)
        case .digits: return Fmt.menuBarNumber(seconds, bySeconds: bySeconds)
        case .none: return ""
        }
    }
}
