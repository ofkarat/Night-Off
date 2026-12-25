// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A part of the panel in the menu bar.
enum PanelBlock: String, CaseIterable, Identifiable {
    case sleepIn, ownTime, atTime, caffeine, caffeineFor, actions, now
    var id: String { rawValue }

    /// The block is made of one to six buttons with times of their own.
    var hasTimes: Bool { self == .sleepIn || self == .caffeineFor }
}

/// What the panel consists of: the blocks in their order, which of them are shown, the times of the buttons, and how it looks.
struct PanelLayout: Equatable {
    enum Scheme: CaseIterable {
        case quick, usual, full

        var blocks: [PanelBlock] {
            switch self {
            case .quick: return [.sleepIn, .caffeine]
            case .usual: return [.sleepIn, .ownTime, .caffeine]
            case .full: return PanelBlock.allCases
            }
        }
    }

    private static let oldOrder: [PanelBlock] = [.sleepIn, .ownTime, .caffeine, .caffeineFor, .actions]
    static let timesLimit = 6
    static let standardTimes: [PanelBlock: [Int]] = [.sleepIn: [900, 1800, 3600], .caffeineFor: [3600, 7200, 14_400]]

    private(set) var order = PanelBlock.allCases
    private(set) var on = Set(Scheme.usual.blocks)
    private var times = Self.standardTimes

    /// The name of the app with "Open Window" and "Settings".
    var hasHeader = true
    /// Under every button with a time: when it will be over.
    var showsEnds = true
    /// The theme of the panel; nil: the same as in the windows.
    var theme: String?

    /// The blocks to show, from top to bottom.
    var shown: [PanelBlock] { order.filter(on.contains) }

    /// While Caffeine is on, everything stays where it is and its buttons appear under it. A panel without its block gets it too, otherwise
    /// there would be no way to turn it off: after the times of Caffeine, or at the end.
    func shown(isAwake: Bool) -> [PanelBlock] {
        var blocks = shown
        guard isAwake, !blocks.contains(.caffeine) else { return blocks }
        blocks.insert(.caffeine, at: blocks.firstIndex(of: .caffeineFor).map { $0 + 1 } ?? blocks.count)
        return blocks
    }

    /// The ready-made scheme this layout is equal to. The times of the buttons and the look do not matter.
    var scheme: Scheme? { order == PanelBlock.allCases ? Scheme.allCases.first { Set($0.blocks) == on } : nil }

    func times(_ block: PanelBlock) -> [Int] { times[block] ?? [] }

    // MARK: Changes

    mutating func choose(_ scheme: Scheme) {
        order = PanelBlock.allCases
        on = Set(scheme.blocks)
    }

    /// An empty panel would be of no use: the last block stays.
    func canTurnOff(_ block: PanelBlock) -> Bool { on != [block] }

    mutating func set(_ block: PanelBlock, _ isOn: Bool) {
        if isOn { on.insert(block) } else if canTurnOff(block) { on.remove(block) }
    }

    mutating func move(from: Int, to: Int) {
        guard order.indices.contains(from), order.indices.contains(to) else { return }
        order.insert(order.remove(at: from), at: to)
    }

    /// One button at least; zeros and repetitions are not kept.
    mutating func setTimes(_ list: [Int], for block: PanelBlock) {
        let clean = QuickButtons.clean(list, limit: Self.timesLimit)
        if block.hasTimes, !clean.isEmpty { times[block] = clean }
    }

    // MARK: Settings

    var stored: [String: Any] {
        var all: [String: Any] = ["order": order.map(\.rawValue), "on": order.filter(on.contains).map(\.rawValue), "header": hasHeader, "ends": showsEnds]
        for block in PanelBlock.allCases where block.hasTimes { all[block.rawValue] = times(block) }
        if let theme { all["theme"] = theme }
        return all
    }

    init() {}

    init(stored: Any?) {
        guard let saved = stored as? [String: Any] else { return }
        var seen: Set<PanelBlock> = []
        let known = (saved["order"] as? [String] ?? []).compactMap(PanelBlock.init).filter { seen.insert($0).inserted }
        // The blocks of version 2.2 in their usual order: the new ones take their usual places among them.
        // In an order of the user's own a block this list has never heard of comes last.
        order = known == Self.oldOrder ? PanelBlock.allCases : known + PanelBlock.allCases.filter { !known.contains($0) }
        let kept = Set((saved["on"] as? [String] ?? []).compactMap(PanelBlock.init))
        if !kept.isEmpty { on = kept }
        for block in PanelBlock.allCases where block.hasTimes { setTimes(saved[block.rawValue] as? [Int] ?? [], for: block) }
        hasHeader = saved["header"] as? Bool ?? true
        showsEnds = saved["ends"] as? Bool ?? true
        theme = saved["theme"] as? String
    }
}
