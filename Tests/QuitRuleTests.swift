// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func quitRuleTests() async {
    let safari = ChosenApp(id: "com.apple.Safari", name: "Safari"), music = ChosenApp(id: "com.apple.Music", name: "Music"), old = ChosenApp(id: "com.example.gone", name: "Gone")

    await test("which programs to quit: each mode has a list of its own") {
        var rule = QuitRule()
        expect(rule.quits(safari.id) && rule.quits(""), "all of them at first")
        rule.choose(safari, true); rule.choose(music, true); rule.choose(safari, true)
        equal(rule.chosen, [music, safari], "by name, each once"); expect(!rule.quits(safari.id) && rule.quits("com.apple.Notes"))
        rule.mode = .only
        equal(rule.chosen, []); expect(!rule.quits(safari.id) && !rule.quits("com.apple.Notes"))
        rule.choose(old, true)
        expect(rule.quits(old.id) && !rule.quits(music.id))
        rule.mode = .allExcept
        equal(rule.chosen, [music, safari])
        rule.choose(music, false)
        expect(rule.quits(music.id) && !rule.isChosen(music.id))
    }
    await test("the lists are remembered, broken ones do no harm") {
        var rule = QuitRule()
        rule.choose(safari, true)
        rule.mode = .only
        rule.choose(old, true)
        equal(QuitRule(stored: rule.stored), rule)
        for broken in [nil, "x", ["mode": "dance"], ["kept": 5], ["kept": [["name": "?"]]]] as [Any?] { equal(QuitRule(stored: broken), QuitRule()) }
        equal(QuitRule(stored: ["kept": [["id": "a"], ["id": "a", "name": "b"]]]).chosen, [ChosenApp(id: "a", name: "a")])
    }
    await test("the button says what it is going to do") {
        let name = "com.ab.nightoff.tests.rule.\(getpid())", defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name); Loc.apply(.system) }
        let settings = Settings(defaults: defaults)
        settings.language = .en
        equal(settings.title(.quitApps), "Quit all apps"); equal(settings.title(.sleep), "Put the Mac to sleep")
        settings.quitRule.choose(safari, true)
        equal(settings.title(.quitApps), "Quit all apps except the chosen ones")
        settings.quitRule.mode = .only
        equal(settings.title(.quitApps), "Quit chosen apps")
    }
    await test("the list to choose from: the open ones first, Finder and Night Off are not in it") {
        func app(_ id: String, _ name: String, open: Bool = false) -> InstalledApps.App { .init(id: id, name: name, url: URL(fileURLWithPath: "/Applications/\(name).app"), isOpen: open) }
        let list = InstalledApps.sorted(found: [app("b", "Beta"), app("a", "Alpha"), app("own", "Night Off"), app("com.apple.finder", "Finder"), app("z", "Zed")],
                                        running: [app("z", "Zed", open: true), app("y", "Elsewhere", open: true)], own: "own")
        equal(list.map(\.name), ["Elsewhere", "Zed", "Alpha", "Beta"]); equal(list.filter(\.isOpen).count, 2)
    }
}
