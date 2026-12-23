// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// What Night Off can do when the time is up, in the order it is done.
enum NightAction: String, CaseIterable, Codable, Identifiable {
    case pause, mute, quitApps, bluetooth, wifi, lock, sleep

    /// The order of the buttons until the user changes it.
    static let standardOrder: [NightAction] = [.sleep, .lock, .pause, .mute, .wifi, .bluetooth, .quitApps]

    var id: String { rawValue }

    var isOnByDefault: Bool { [.pause, .lock, .sleep].contains(self) }

    /// "Put the Mac to sleep".
    var title: String {
        switch self {
        case .pause: return L("Pause media")
        case .mute: return L("Turn off the sound")
        case .quitApps: return L("Quit all apps")
        case .bluetooth: return L("Turn off Bluetooth")
        case .wifi: return L("Turn off Wi-Fi")
        case .lock: return L("Lock the screen")
        case .sleep: return L("Put the Mac to sleep")
        }
    }

    /// One word for the line under the buttons: "Sleep, lock, pause".
    var word: String {
        switch self {
        case .pause: return L("pause")
        case .mute: return L("sound")
        case .quitApps: return L("apps")
        case .bluetooth: return L("Bluetooth")
        case .wifi: return L("Wi-Fi")
        case .lock: return L("lock")
        case .sleep: return L("sleep")
        }
    }
}
