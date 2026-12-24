// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

struct GeneralPage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var lid: ClosedLid
    let device: SettingsView.Device
    @UIState private var opensAtLogin = false
    @UIState private var loginNeedsApproval = false
    /// The window of macOS for the password is open.
    @UIState private var isRemoving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Card(padding: 0) {
                SettingsRow(title: L("Language")) {
                    PopUp(label: L("Language"), choices: [(AppLanguage.system, L("Same as the system"))] + AppLanguage.all.map { ($0, $0.ownName) },
                          selection: $settings.language)
                }
                .padding(.horizontal, 14)
            }
            Part(title: L("Theme")) {
                Card(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        SettingsRow(title: L("Change together with the system"), note: L("One theme by day, another by night")) {
                            toggle(L("Change together with the system"), $settings.followsSystem)
                        }
                        if settings.followsSystem {
                            Heading(L("By day")).padding(.bottom, 5)
                            themes($settings.dayTheme).padding(.bottom, 13)
                            Heading(L("By night")).padding(.bottom, 5)
                            themes($settings.nightTheme)
                        } else {
                            themes($settings.theme).padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 13)
                }
            }
            Part(title: L("App icon")) {
                Card {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(AppIcon.allCases, id: \.self) { icon in
                            PictureChoice(title: icon.title, isSelected: settings.icon == icon, radius: 20, action: { settings.icon = icon }) {
                                AppIconView(icon: icon, side: 52).padding(10)
                            }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    RedButtonSign()
                    Heading(L("The red button of the window"))
                }
                .padding(.leading, 4)
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(CloseAction.allCases, id: \.self) { action in
                            if action != CloseAction.allCases.first { Divide() }
                            ChoiceRow(title: action.title, note: action.note(showsInMenuBar: settings.showsInMenuBar), isChosen: settings.closing == action) { settings.closing = action }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(verbatim: L("The red button of the window")))
            }
            Card(padding: 0) {
                VStack(spacing: 0) {
                    SettingsRow(title: L("Open at login"), note: loginNeedsApproval ? L("Allow Night Off in System Settings, General, Login Items") : nil) {
                        toggle(L("Open at login"), Binding(get: { opensAtLogin }, set: { isOn in
                            LoginItem.set(isOn)
                            if DryRun.isOn { opensAtLogin = isOn } else { look() }
                        }))
                    }
                    Divide()
                    SettingsRow(title: L("Warn in advance")) {
                        PopUp(label: L("Warn in advance"), choices: Settings.warningChoices.map { ($0, Self.warningTitle($0)) }, selection: $settings.warning)
                    }
                    if lid.hasPermission {
                        Divide()
                        SettingsRow(title: L("Permission for the closed lid")) { RowButton(L("Remove"), removePermission).disabled(isRemoving) }
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .onAppear(perform: look)
    }

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(verbatim: title) }.toggleStyle(ThemeToggleStyle())
    }

    private func themes(_ choice: Binding<Theme>) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Theme.all) { theme in
                PictureChoice(title: theme.name(), isSelected: choice.wrappedValue == theme, radius: 14, action: { choice.wrappedValue = theme }) {
                    ThemePicture(theme: theme).padding(3)
                }
            }
        }
        // The pictures stand in line with the texts.
        .padding(.horizontal, -3)
    }

    private func look() {
        opensAtLogin = device.opensAtLogin ?? LoginItem.isOn
        loginNeedsApproval = device.opensAtLogin == nil && LoginItem.needsApproval
        lid.refresh()
    }

    private func removePermission() {
        isRemoving = true
        settings.staysAwakeShut = false
        Task { @MainActor in
            await lid.forbid()
            isRemoving = false
        }
    }

    static func warningTitle(_ seconds: Int) -> String { seconds == 0 ? L("Do not warn") : Fmt.words(seconds) }
}

extension CloseAction {
    var title: String {
        switch self {
        case .menuBar: return L("Goes to the menu bar")
        case .dock: return L("Stays in the Dock")
        case .quit: return L("Quits for good")
        }
    }

    func note(showsInMenuBar: Bool) -> String {
        switch self {
        case .menuBar where !showsInMenuBar: return L("The icon in the menu bar is off, so I stay in the Dock.")
        case .menuBar: return L("The icon leaves the Dock. The app waits in the menu bar, takes next to nothing and is back in a second.")
        case .dock: return L("As with most apps: the dot under the icon shows that it is running.")
        case .quit: return L("Then neither the timer nor Caffeine nor the menu bar work.")
        }
    }
}

/// The red button of a window, as macOS shows it under the pointer.
private struct RedButtonSign: View {
    var body: some View {
        Circle()
            .fill(Tone(0xFF5F57).color)
            .overlay(Circle().strokeBorder(Tone(0xE0443E).color, lineWidth: 0.75))
            .overlay(Image(systemName: "xmark").font(.system(size: 7, weight: .black)).foregroundStyle(Tone(0x5A0A06).color))
            .frame(width: 14, height: 14)
            .accessibilityHidden(true)
    }
}

/// One of several answers, with an explanation.
private struct ChoiceRow: View {
    let title: String
    let note: String
    let isChosen: Bool
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            SettingsRow(title: title, note: note, sign: { mark }) { EmptyView() }.multilineTextAlignment(.leading)
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityHint(Text(verbatim: note))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// The line grows inwards: a choice moves nothing.
    private var mark: some View {
        Circle()
            .strokeBorder((isChosen ? palette.accent : palette.secondary).color, lineWidth: isChosen ? 5.5 : 1.5)
            .frame(width: 18, height: 18)
    }
}

/// A picture with its name under it: a theme or an icon.
private struct PictureChoice<Picture: View>: View {
    let title: String
    let isSelected: Bool
    /// The corner radius of the ring around the chosen picture.
    let radius: CGFloat
    let action: () -> Void
    @ViewBuilder let picture: () -> Picture
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                picture().overlay {
                    if isSelected { RoundedRectangle(cornerRadius: radius, style: .continuous).inset(by: 1).stroke(palette.accent.color, lineWidth: 2) }
                }
                Text(verbatim: title)
            }
        }
        .buttonStyle(NameStyle(isSelected: isSelected))
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private struct NameStyle: ButtonStyle {
        let isSelected: Bool
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isSelected: isSelected) }
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .foregroundStyle((isSelected ? palette.accent : isHovered ? palette.text : palette.secondary).color)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .focusRing(RoundedRectangle(cornerRadius: 10, style: .continuous), isFocused)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
    }
}

/// A small window with the background of a theme.
private struct ThemePicture: View {
    let theme: Theme
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        ThemeBackground()
            .environment(\.palette, Palette(theme))
            .frame(height: 50)
            .clipShape(shape)
            .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
    }
}
