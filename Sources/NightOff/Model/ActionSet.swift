// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The buttons of the actions: which there are, in which order, and which are on at every launch.
/// The order is only for the eye: the night routine has its own.
struct ActionSet: Equatable {
    private(set) var order: [NightAction]
    private(set) var removed: [NightAction]
    /// A removed action keeps its switch for the case it is put back.
    private(set) var on: Set<NightAction>

    static let standard = ActionSet(on: Set(NightAction.allCases.filter(\.isOnByDefault)))

    /// All the buttons in the usual order.
    init(on: Set<NightAction>) {
        order = NightAction.standardOrder
        removed = []
        self.on = on
    }

    // MARK: Changes

    mutating func set(_ action: NightAction, _ isOn: Bool) {
        if isOn { on.insert(action) } else { on.remove(action) }
    }

    mutating func remove(_ action: NightAction) {
        guard let index = order.firstIndex(of: action) else { return }
        order.remove(at: index)
        removed.append(action)
    }

    mutating func putBack(_ action: NightAction) {
        guard let index = removed.firstIndex(of: action) else { return }
        removed.remove(at: index)
        order.append(action)
    }

    mutating func move(from: Int, to: Int) {
        guard order.indices.contains(from), order.indices.contains(to) else { return }
        order.insert(order.remove(at: from), at: to)
    }

    /// Version 2.1 had another usual order. An order made by hand stays.
    mutating func renewUsualOrder() {
        guard order == NightAction.allCases.filter(order.contains) else { return }
        order = NightAction.standardOrder.filter(order.contains)
    }

    // MARK: Settings

    var stored: [String: [String]] {
        ["order": order.map(\.rawValue), "removed": removed.map(\.rawValue), "on": NightAction.allCases.filter(on.contains).map(\.rawValue)]
    }

    init?(stored: Any?) {
        guard let lists = stored as? [String: [String]], let order = lists["order"] else { return nil }
        func actions(_ names: [String]?) -> [NightAction] {
            var seen: Set<NightAction> = []
            return (names ?? []).compactMap(NightAction.init).filter { seen.insert($0).inserted }
        }
        let kept = actions(order), away = actions(lists["removed"]).filter { !kept.contains($0) }
        // An action this list has never heard of comes last.
        self.order = kept + NightAction.standardOrder.filter { !kept.contains($0) && !away.contains($0) }
        self.removed = away
        self.on = Set(actions(lists["on"]))
    }
}
