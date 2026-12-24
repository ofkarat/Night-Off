// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// "Reset everything": one press, and all that can be chosen is as on the first day. A running timer goes on.
/// A press by mistake can be taken back.
@MainActor
struct FactoryReset {
    private static let keys = Settings.keys + WindowPlaces.Kind.allCases.map(\.rawValue)

    private let settings: Settings
    private let updates: UpdateController
    private let defaults: UserDefaults
    private let saved: [String: Any]
    private let checkedForUpdates: Bool
    private let openedAtLogin: Bool

    init(_ settings: Settings, _ updates: UpdateController, defaults: UserDefaults = AppPaths.defaults) {
        self.settings = settings
        self.updates = updates
        self.defaults = defaults
        saved = Dictionary(uniqueKeysWithValues: Self.keys.compactMap { key in defaults.object(forKey: key).map { (key, $0) } })
        checkedForUpdates = updates.isAutomatic
        openedAtLogin = !DryRun.isOn && LoginItem.isOn

        settings.reset()
        Self.keys.forEach(defaults.removeObject)
        updates.isAutomatic = true
        if openedAtLogin { LoginItem.set(false) }
        journal(J("All settings are as on the first day"))
    }

    func undo() {
        saved.forEach { defaults.set($1, forKey: $0) }
        settings.reload()
        updates.isAutomatic = checkedForUpdates
        if openedAtLogin { LoginItem.set(true) }
        journal(J("The settings from before the reset are back"))
    }
}
