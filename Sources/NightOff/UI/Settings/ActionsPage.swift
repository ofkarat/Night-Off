// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// Which buttons of actions there are, in which order, and which are on at every launch.
struct ActionsPage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    let apps: InstalledApps
    let device: SettingsView.Device
    @UIState private var password: ScreenLock.PasswordAfterSleep?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if !set.order.isEmpty {
                Card(padding: 0) {
                    ReorderRows(ids: set.order, name: \.title, move: { settings.moveAction(from: $0, to: $1) }, delete: settings.remove) { action in
                        VStack(spacing: 0) {
                            row(action)
                            if action == .lock, limits.problems[.lock] != nil { passwordRow }
                        }
                    }
                }
            }
            if !set.removed.isEmpty {
                Part(title: L("Removed")) {
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(set.removed) { action in
                                removedRow(action)
                                if action != set.removed.last { Divide() }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(verbatim: L("What is on here is chosen at every launch. Drag to change the order, right-click to remove a button."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondary.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { settings.restoreStandardActions() } label: { Text(verbatim: L("Restore defaults")).font(.system(size: 13, weight: .medium)) }
                    .buttonStyle(WordButtonStyle(tone: \.secondary))
                    .disabled(set == .standard)
            }
            .padding(.horizontal, 4)
            if set.order.contains(.quitApps) { QuitApps(settings: settings, apps: apps) }
            Card(padding: 0) {
                SettingsRow(title: L("Restore after waking up"), note: L("Wi-Fi, Bluetooth and sound become as they were"), sign: { symbol("arrow.counterclockwise") }) {
                    toggle(L("Restore after waking up"), Binding(get: { settings.restoresAfterWake && settings.canRestoreAfterWake }, set: { settings.restoresAfterWake = $0 }))
                }
                .padding(.horizontal, 14)
                .disabled(!settings.canRestoreAfterWake)
            }
            if device.hasBattery { lowBattery }
        }
        .task {
            if limits.problems[.lock] != nil, device.password == nil { password = await ScreenLock.passwordAfterSleep() }
        }
    }

    private var set: ActionSet { settings.actions }

    // MARK: Actions

    private func row(_ action: NightAction) -> some View {
        let problem = limits.problems[action]
        return SettingsRow(title: settings.title(action), note: note(action), sign: { SignTile { ActionSign(action: action, size: 14) } }) {
            toggle(settings.title(action), Binding(get: { set.on.contains(action) && problem == nil }, set: { isOn in
                settings.setDefault(action, isOn)
                if isOn { limits.allow(action) { settings.setDefault(action, false) } }
            }))
            .disabled(problem != nil)
        }
    }

    private func removedRow(_ action: NightAction) -> some View {
        SettingsRow(title: action.title, sign: { SignTile { ActionSign(action: action, size: 14) } }) {
            RowButton(L("Put back")) { settings.putBack(action) }.accessibilityLabel(Text(verbatim: L("Put back") + ": " + action.title))
        }
    }

    private func note(_ action: NightAction) -> String? {
        if let problem = limits.problems[action] { return problem.text }
        switch action {
        case .quitApps: return L("Apps with unsaved documents stay open")
        case .bluetooth: return device.hasBuiltInKeyboard ? nil : L("You will be able to wake the Mac with the power button")
        default: return nil
        }
    }

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(verbatim: title) }.toggleStyle(ThemeToggleStyle())
    }

    private func symbol(_ name: String) -> some View {
        SignTile { Image(systemName: name).font(.system(size: 14, weight: .medium)) }
    }

    /// Only where macOS has no function that locks the screen.
    private var passwordRow: some View {
        let state = device.password ?? password
        return VStack(alignment: .leading, spacing: 8) {
            Label { Text(verbatim: passwordText(state)).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: state == .immediately ? "checkmark.circle" : "exclamationmark.triangle")
            }
            .font(.system(size: 11.5))
            .foregroundStyle(palette.secondary.color)
            Button { ScreenLock.openSettings() } label: { Text(verbatim: L("Open Lock Screen Settings")) }
                .buttonStyle(ChipButtonStyle(height: 28, wide: false, bordered: true))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 42)
        .padding(.bottom, 12)
    }

    private func passwordText(_ state: ScreenLock.PasswordAfterSleep?) -> String {
        switch state {
        case .immediately: return L("The password is required right after sleep")
        case .delayed: return L("The password is required, but not right after sleep")
        case .off: return L("The password after sleep is off")
        case .unknown, nil: return L("Could not find out whether the password after sleep is on")
        }
    }

    // MARK: Low battery

    private var lowBattery: some View {
        Part(title: L("Low battery")) {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    SettingsRow(title: L("Put the Mac to sleep"), note: L("Works without a timer while Night Off is open"), sign: { symbol("battery.25percent") }) {
                        toggle(L("Low battery") + ". " + L("Put the Mac to sleep"), $settings.sleepsOnLowBattery)
                    }
                    Divide()
                    SettingsRow(title: L("At a charge of"), sign: { symbol("percent") }) {
                        HStack(spacing: 10) {
                            ThemeSlider(label: L("At a charge of"), value: $settings.lowBatteryLevel, range: LowBatteryGuard.levels, spoken: { Fmt.percent($0) }).frame(width: 190)
                            Text(verbatim: Fmt.percent(settings.lowBatteryLevel))
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .frame(width: 42, alignment: .trailing)
                                .accessibilityHidden(true)
                        }
                    }
                    .disabled(!settings.sleepsOnLowBattery)
                }
                .padding(.horizontal, 14)
            }
        }
    }
}
