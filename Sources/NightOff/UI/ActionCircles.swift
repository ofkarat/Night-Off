// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The round switches of the actions, in the order chosen in Settings. A press here is for this time only.
struct ActionCircles: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    /// All seven of them take this width; fewer stand in the middle.
    let room: CGFloat
    var size: CGFloat = 38

    var body: some View {
        HStack(spacing: (room - 7 * size) / 6) {
            ForEach(settings.actions.order) { circle($0) }
        }
        .frame(maxWidth: .infinity)
    }

    private func circle(_ action: NightAction) -> some View {
        let problem = limits.problems[action]
        let isOn = settings.chosen.contains(action) && problem == nil
        return Button {
            settings.choose(action, !isOn)
            if !isOn { limits.allow(action) { settings.choose(action, false) } }
        } label: { ActionSign(action: action, size: size * 0.42) }
            .buttonStyle(RoundButtonStyle(size: size, selected: isOn, isSwitch: true))
            .disabled(problem != nil)
            .help(problem.map { settings.title(action) + ". " + $0.text } ?? settings.title(action))
            .accessibilityLabel(Text(verbatim: settings.title(action)))
            .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}

/// "Sleep, lock, pause".
struct ActionLine: View {
    let actions: [NightAction]
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: Self.text(actions))
            .font(.system(size: 12.5))
            .foregroundStyle(palette.secondary.color)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            // The same height with one action and with all of them.
            .frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16)
    }

    static func text(_ actions: [NightAction]) -> String { actions.isEmpty ? L("Nothing is selected") : Fmt.list(actions.map(\.word)) }
}
