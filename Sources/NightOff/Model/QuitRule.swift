// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A program the user has chosen. The name is kept for the case it is not on this Mac any more.
struct ChosenApp: Equatable, Identifiable {
    /// "com.apple.Safari"
    let id: String
    let name: String
}

/// Which programs "Quit all apps" is about: all but the chosen ones, or only the chosen ones.
struct QuitRule: Equatable {
    enum Mode: String { case allExcept, only }

    var mode = Mode.allExcept
    /// Each mode has a list of its own: what was to stay open must not be closed because the mode has changed.
    private(set) var kept: [ChosenApp] = []
    private(set) var closed: [ChosenApp] = []

    /// The list of the current mode.
    var chosen: [ChosenApp] { mode == .allExcept ? kept : closed }

    func isChosen(_ id: String) -> Bool { chosen.contains { $0.id == id } }

    func quits(_ id: String) -> Bool { mode == .allExcept ? !isChosen(id) : isChosen(id) }

    // MARK: Changes

    mutating func choose(_ app: ChosenApp, _ isOn: Bool) {
        var list = chosen.filter { $0.id != app.id }
        if isOn {
            list.append(app)
            list.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        if mode == .allExcept { kept = list } else { closed = list }
    }

    // MARK: Settings

    var stored: [String: Any] {
        func plain(_ list: [ChosenApp]) -> [[String: String]] { list.map { ["id": $0.id, "name": $0.name] } }
        return ["mode": mode.rawValue, "kept": plain(kept), "closed": plain(closed)]
    }

    init() {}

    init(stored: Any?) {
        guard let saved = stored as? [String: Any] else { return }
        func apps(_ key: String) -> [ChosenApp] {
            var seen: Set<String> = []
            return (saved[key] as? [[String: String]] ?? []).compactMap { app in
                guard let id = app["id"], !id.isEmpty, seen.insert(id).inserted else { return nil }
                return ChosenApp(id: id, name: app["name"] ?? id)
            }
        }
        mode = (saved["mode"] as? String).flatMap(Mode.init) ?? .allExcept
        kept = apps("kept")
        closed = apps("closed")
    }
}
