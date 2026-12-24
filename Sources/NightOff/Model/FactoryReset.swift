// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// "Reset everything": all that can be chosen is as on the first day again. A running timer goes on.
@MainActor
enum FactoryReset {
    /// Without a change there is nothing to reset.
    static func isNeeded(_ settings: Settings, _ updates: UpdateController, opensAtLogin: Bool) -> Bool {
        settings.isChanged || !updates.isAutomatic || opensAtLogin
    }

    static func run(_ settings: Settings, _ updates: UpdateController, defaults: UserDefaults = AppPaths.defaults) {
        settings.reset()
        WindowPlaces.Kind.allCases.forEach { defaults.removeObject(forKey: $0.rawValue) }
        updates.isAutomatic = true
        if LoginItem.isOn { LoginItem.set(false) }
        journal(J("All settings are as on the first day"))
    }
}
