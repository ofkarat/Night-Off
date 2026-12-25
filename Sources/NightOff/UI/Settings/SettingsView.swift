// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable {
    case general, buttons, actions, menuBar, support, about

    var title: String {
        switch self {
        case .general: return L("General")
        case .buttons: return L("Buttons")
        case .actions: return L("Actions")
        case .menuBar: return L("Menu bar")
        case .support: return L("Support")
        case .about: return L("About")
        }
    }

    /// Nil: the cup, which Apple's symbols do not have.
    var symbol: String? {
        switch self {
        case .general: return "slider.horizontal.3"
        case .buttons: return "square.grid.2x2"
        case .actions: return "checklist"
        case .menuBar: return "menubar.rectangle"
        case .support: return nil
        case .about: return "info.circle"
        }
    }
}

/// Which page of the settings is open; the menus choose it too.
@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var tab: SettingsTab
    init(_ tab: SettingsTab = .general) { self.tab = tab }

    /// The settings always begin with their first page, unless another one is asked for. A window that is open already stays where it is.
    func open(_ asked: SettingsTab?, isOpen: Bool) { if let new = asked ?? (isOpen ? nil : .general), new != tab { tab = new } }
}

/// The Settings window (Command-comma): the menu on one side, a page on the other.
struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    @ObservedObject var lid: ClosedLid
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject var updates: UpdateController
    var apps = InstalledApps()
    var device = Device()

    /// What the pages show about this Mac. The snapshots show other Macs too.
    struct Device {
        var hasBattery = false
        var hasBuiltInKeyboard = true
        var password: ScreenLock.PasswordAfterSleep?
        var opensAtLogin: Bool?
    }

    static let size = CGSize(width: 880, height: 640), smallest = CGSize(width: 720, height: 520)
    /// However wide the window is, a line is not longer than this.
    static let widest: CGFloat = 640
    private static let header: CGFloat = 52

    var body: some View {
        Themed(settings: settings) {
            HStack(spacing: 0) {
                Sidebar(navigation: navigation, hasNews: updates.found != nil)
                    .padding(.top, Self.header)
                    .frame(width: 206)
                VStack(spacing: 0) {
                    Text(verbatim: navigation.tab.title)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: Self.widest, minHeight: Self.header, maxHeight: Self.header, alignment: .leading)
                        .padding(.horizontal, 26)
                    if navigation.tab == .menuBar {
                        // It scrolls by itself: the picture next to the choices stays where it is.
                        MenuPage(settings: settings, limits: limits)
                    } else {
                        ScrollView(.vertical) { page.modifier(PageMargins()) }
                            // Every page begins at its top.
                            .id(navigation.tab)
                    }
                }
            }
            .background(ThemeBackground())
            // A click on an empty place ends the typing: no number stays chosen.
            .contentShape(Rectangle())
            .gesture(TapGesture().onEnded { NSApp.keyWindow?.makeFirstResponder(nil) })
        }
    }

    @ViewBuilder private var page: some View {
        switch navigation.tab {
        case .general: GeneralPage(settings: settings, lid: lid, device: device)
        case .buttons: ButtonsPage(settings: settings)
        case .actions: ActionsPage(settings: settings, limits: limits, apps: apps, device: device)
        case .menuBar: EmptyView()
        case .support: SupportPage(settings: settings)
        case .about: AboutPage(settings: settings, updates: updates, device: device)
        }
    }
}

/// The room around a page.
struct PageMargins: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: SettingsView.widest)
            .padding(.horizontal, 26)
            .padding(.top, 6)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
    }
}

private struct Sidebar: View {
    @ObservedObject var navigation: SettingsNavigation
    let hasNews: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                Button { navigation.tab = tab } label: {
                    HStack(spacing: 10) {
                        Group {
                            if let symbol = tab.symbol { Image(systemName: symbol).font(.system(size: 14, weight: .medium)) } else { CupSign(size: 16) }
                        }
                        .foregroundStyle((navigation.tab == tab ? palette.onText : palette.accent).color)
                        .frame(width: 20)
                        Text(verbatim: tab.title).font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        if tab == .about, hasNews, navigation.tab != tab { NewsDot() }
                    }
                }
                .buttonStyle(ItemStyle(isSelected: navigation.tab == tab))
                .accessibilityLabel(Text(verbatim: tab.title))
                .accessibilityAddTraits(navigation.tab == tab ? .isSelected : [])
            }
            Spacer(minLength: 0)
            Text(verbatim: "Night Off " + AboutPage.version)
                .font(.system(size: 12))
                .foregroundStyle(palette.secondary.color)
                .padding(.leading, 10)
                .padding(.bottom, 14)
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .frame(maxHeight: .infinity)
        .background { palette.sidebar.color.padding(.top, -60).accessibilityHidden(true) }
        .overlay(alignment: .trailing) { palette.line.color.frame(width: 1).padding(.top, -60).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: L("Settings")))
    }

    private struct ItemStyle: ButtonStyle {
        let isSelected: Bool
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isSelected: isSelected) }

        private struct Face: View {
            let configuration: Configuration
            let isSelected: Bool
            @Environment(\.palette) private var palette
            @Environment(\.isFocused) private var isFocused
            @UIState private var isHovered = false

            var body: some View {
                let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
                configuration.label
                    .foregroundStyle((isSelected ? palette.onText : palette.text).color)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background {
                        if isSelected { shape.fill(palette.on.gradient) } else if isHovered || configuration.isPressed { shape.fill((configuration.isPressed ? palette.buttonPressed : palette.button).color) }
                    }
                    .focusRing(shape, isFocused)
                    .contentShape(shape)
                    .onHover { isHovered = $0 }
            }
        }
    }
}

/// A row of a card: a sign, a title with an explanation under it, and one control. All controls end at the same edge.
struct SettingsRow<Sign: View, Control: View>: View {
    let title: String
    var note: String?
    @ViewBuilder var sign: () -> Sign
    @ViewBuilder var control: () -> Control
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 12) {
            sign()
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle((isEnabled ? palette.text : palette.secondary).color)
                if let note {
                    Text(verbatim: note).font(.system(size: 11.5)).foregroundStyle(palette.secondary.color)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            control()
        }
        .padding(.vertical, 9)
        .frame(minHeight: 52)
    }
}

/// The button of a row. All of them are as wide as the widest one, so that they stand in a column.
struct RowButton: View {
    let title: String
    let isRed: Bool
    let action: () -> Void

    init(_ title: String, isRed: Bool = false, _ action: @escaping () -> Void) {
        self.title = title
        self.isRed = isRed
        self.action = action
    }

    var body: some View {
        Button(action: action) { Text(verbatim: title).frame(width: Self.width - 2 * Self.margin) }
            .buttonStyle(ChipButtonStyle(height: 30, wide: false, bordered: true, isRed: isRed, margin: Self.margin))
    }

    private static let margin: CGFloat = 12

    static var width: CGFloat {
        let font = NSFont.systemFont(ofSize: 13, weight: .medium)
        let titles = [L("Check"), L("Show"), L("Open"), L("Update"), L("Put back"), L("Remove"), L("Reset")]
        return max(104, (titles.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0).rounded(.up) + 2 * margin + 2)
    }
}

extension SettingsRow where Sign == EmptyView {
    init(title: String, note: String? = nil, @ViewBuilder control: @escaping () -> Control) {
        self.init(title: title, note: note, sign: { EmptyView() }, control: control)
    }
}

/// The tile with a sign at the beginning of a row.
struct SignTile<Sign: View>: View {
    var isRed = false
    @ViewBuilder var sign: () -> Sign
    @Environment(\.palette) private var palette

    var body: some View {
        sign()
            .foregroundStyle((isRed ? palette.onRed : palette.accent).color)
            .frame(width: 30, height: 30)
            .background((isRed ? palette.red : palette.button).color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A card with its heading above it.
struct Part<Content: View>: View {
    var title: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title { Heading(title).padding(.leading, 4) }
            content()
        }
    }
}

/// A short line with a dot in front of it, perhaps with a title.
struct Point: View {
    var title: String?
    let text: String
    @Environment(\.palette) private var palette

    init(title: String? = nil, _ text: String) {
        self.title = title
        self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "•").foregroundStyle(palette.accent.color).accessibilityHidden(true)
            Group {
                if let title {
                    Text(verbatim: title + " ").fontWeight(.semibold) + Text(verbatim: text).foregroundStyle(palette.secondary.color)
                } else {
                    Text(verbatim: text)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13))
    }
}

extension View {
    /// The news may be in English while the interface goes from right to left: the text itself decides.
    func direction(of text: String) -> some View { environment(\.layoutDirection, Loc.isRightToLeft(text) ? .rightToLeft : .leftToRight) }
}

/// What all sheets have in common: the color, the margins and the width.
struct SheetFace<Content: View>: View {
    var width: CGFloat = 400
    @ViewBuilder var content: () -> Content
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(22)
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .background(palette.panel.color.ignoresSafeArea())
    }
}
