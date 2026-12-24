// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Brings the settings of older versions over to the current ones and removes the old keys.
enum Migration {
    static func run(_ defaults: UserDefaults) {
        // Whoever has used an older version knows where the app goes without a window.
        if defaults.object(forKey: "saidWhereItIs") == nil { defaults.set(traces.contains { defaults.object(forKey: $0) != nil }, forKey: "saidWhereItIs") }
        actions(defaults)
        // The quick buttons of "Countdown" go on as the only ones.
        if let list = defaults.array(forKey: "durationButtons"), defaults.object(forKey: "buttons") == nil { defaults.set(list, forKey: "buttons") }
        // "Custom time" goes on in the panel of the menu bar, where it has no seconds. Version 1.0 kept minutes.
        let own = defaults.object(forKey: "duration") as? Int ?? (defaults.object(forKey: "minutes") as? Int).map { $0 * 60 }
        if let own, defaults.object(forKey: "ownTime") == nil { defaults.set(min(max(own / 60, 1), 1439) * 60, forKey: "ownTime") }
        // "Same as the system" is no longer a theme: the usual one takes its place.
        if defaults.string(forKey: "theme") == "auto" { defaults.removeObject(forKey: "theme") }
        for key in oldKeys where defaults.object(forKey: key) != nil { defaults.removeObject(forKey: key) }
    }

    /// Version 2.1 had a set of actions for each of its two sections; "Countdown" goes on as the only one.
    /// Versions 1.0 and 2.0 kept a switch for each action.
    private static func actions(_ defaults: UserDefaults) {
        guard defaults.object(forKey: "actions") == nil else { return }
        if var set = ActionSet(stored: defaults.object(forKey: "durationActions")) {
            set.renewUsualOrder()
            defaults.set(set.stored, forKey: "actions")
            return
        }
        let old = NightAction.allCases.map { ($0, defaults.object(forKey: $0.oldKey) as? Bool) }
        guard old.contains(where: { $0.1 != nil }) else { return }
        defaults.set(ActionSet(on: Set(old.filter { $0.1 ?? $0.0.isOnByDefault }.map(\.0))).stored, forKey: "actions")
    }

    static let oldKeys = NightAction.allCases.map(\.oldKey)
        + ["mode", "minutes", "clockTime", "duration", "durationActions", "clockActions", "durationButtons", "additionButtons", "loginItemIsSet"]
    /// What an older version leaves behind: the first launch of 2.3, the daily check of 2.1 and later, the choices of the user.
    private static let traces = oldKeys + ["nextUpdateCheck", "checksForUpdates", "windowIsOpen", "mainWindow", "language", "theme", "icon", "warning", "actions", "buttons", "menuBar"]
}

private extension NightAction {
    /// The key of versions 1.0 and 2.0.
    var oldKey: String {
        switch self {
        case .pause: return "stopPlayback"
        case .mute: return "muteSound"
        case .quitApps: return "quitApps"
        case .bluetooth: return "bluetoothOff"
        case .wifi: return "wifiOff"
        case .lock: return "lockScreen"
        case .sleep: return "sleepMac"
        }
    }
}
