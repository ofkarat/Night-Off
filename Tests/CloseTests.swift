// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

/// The red button of the main window.
@MainActor func closeTests() async {
    let name = "com.ab.nightoff.tests.close.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }

    await test("only the main window, only the user and only \"Quits for good\" lead to quitting") {
        for action in CloseAction.allCases {
            for window in [WindowPlaces.Kind.main, .settings] {
                for closer in [CloseAction.Closer.user, .app] {
                    for hasTimer in [false, true] {
                        let quits = action == .quit && window == .main && closer == .user
                        equal(action.outcome(for: window, hasTimer: hasTimer, closedBy: closer), !quits ? .close : hasTimer ? .ask : .quit, "\(action), \(window), \(closer), \(hasTimer)")
                    }
                }
            }
        }
    }
    await test("without a window: in the Dock when the user wants it, or when the menu bar has no sign") {
        for action in CloseAction.allCases {
            expect(DockIcon.isNeeded(hasWindow: true, showsInMenuBar: true, closing: action))
            expect(DockIcon.isNeeded(hasWindow: true, showsInMenuBar: false, closing: action))
            equal(DockIcon.isNeeded(hasWindow: false, showsInMenuBar: true, closing: action), action == .dock)
            expect(DockIcon.isNeeded(hasWindow: false, showsInMenuBar: false, closing: action), "the only way back")
        }
    }
    await test("the explanation tells what really happens without the sign in the menu bar") {
        for action in CloseAction.allCases {
            equal(action.note(showsInMenuBar: true) != action.note(showsInMenuBar: false), action == .menuBar)
        }
        equal(CloseAction.menuBar.note(showsInMenuBar: false), L("The icon in the menu bar is off, so I stay in the Dock."))
    }
    await test("the choice is remembered; an unknown one is the usual one") {
        equal(Settings(defaults: defaults).closing, .dock)
        for action in CloseAction.allCases {
            Settings(defaults: defaults).closing = action
            equal(Settings(defaults: defaults).closing, action)
        }
        defaults.set("somewhere", forKey: "closing")
        equal(Settings(defaults: defaults).closing, .dock)
        equal(CloseAction.allCases, [.dock, .menuBar, .quit], "the usual one comes first")
    }
    await test("the plate \"I am up here\": once, and only for new people") {
        defaults.removePersistentDomain(forName: name)
        for _ in 1...2 { expect(!Settings(defaults: defaults).hasSaidWhereItIs, "new") }
        Settings(defaults: defaults).hasSaidWhereItIs = true
        expect(Settings(defaults: defaults).hasSaidWhereItIs, "once")
        // What the versions 1.0, 2.0, 2.1 and 2.3 leave behind.
        for old in [["minutes": 95], ["duration": 30], ["windowIsOpen": false], ["loginItemIsSet": true], ["buttons": [600]]] as [[String: Any]] {
            defaults.removePersistentDomain(forName: name)
            old.forEach { defaults.set($1, forKey: $0) }
            let settings = Settings(defaults: defaults)
            expect(settings.hasSaidWhereItIs, "\(old)"); equal(settings.closing, .dock)
        }
    }
}
