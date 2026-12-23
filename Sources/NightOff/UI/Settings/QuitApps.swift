// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// Which programs "Quit all apps" is about.
struct QuitApps: View {
    @ObservedObject var settings: Settings
    @ObservedObject var apps: InstalledApps
    @UIState private var isChoosing = false
    @Environment(\.palette) private var palette

    var body: some View {
        Part(title: L("Which apps to quit")) {
            Card(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Segments(label: L("Which apps to quit"), choices: [(QuitRule.Mode.allExcept, L("All except chosen")), (.only, L("Only chosen"))], selection: $settings.quitRule.mode)
                        .padding(.vertical, 12)
                    if rule.chosen.isEmpty {
                        Text(verbatim: rule.mode == .allExcept ? L("Nothing is chosen: all apps will quit") : L("Nothing is chosen: no app will quit"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.secondary.color)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 2)
                            .padding(.bottom, 12)
                    } else {
                        ForEach(rule.chosen) { app in
                            Divide()
                            row(app)
                        }
                        Divide().padding(.bottom, 12)
                    }
                    Button { isChoosing = true } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "plus").font(.system(size: 11, weight: .semibold))
                            Text(verbatim: L("Choose apps"))
                        }
                    }
                    .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
                    .popover(isPresented: $isChoosing, arrowEdge: .bottom) {
                        AppChooser(settings: settings, apps: apps).background(palette.panel.color.padding(-40))
                    }
                    .padding(.bottom, 13)
                }
                .padding(.horizontal, 14)
            }
        }
        .onAppear { apps.look() }
    }

    private var rule: QuitRule { settings.quitRule }

    private func row(_ app: ChosenApp) -> some View {
        HStack(spacing: 11) {
            Image(nsImage: apps.icon(app.id)).resizable().interpolation(.high).frame(width: 28, height: 28).accessibilityHidden(true)
            Text(verbatim: app.name).font(.system(size: 13, weight: .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            Button { settings.quitRule.choose(app, false) } label: { Image(systemName: "xmark.circle").font(.system(size: 15)) }
                .buttonStyle(WordButtonStyle(tone: \.secondary))
                .help(L("Remove"))
                .accessibilityLabel(Text(verbatim: L("Remove") + ": " + app.name))
        }
        .frame(minHeight: 44)
    }
}

/// All programs of the Mac with a box to tick; the open ones come first.
struct AppChooser: View {
    @ObservedObject var settings: Settings
    @ObservedObject var apps: InstalledApps
    @UIState private var words = ""
    @FocusState private var isSearching: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            search
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 1) {
                    part(L("Open now"), found.filter(\.isOpen))
                    part(L("All apps"), found.filter { !$0.isOpen })
                }
            }
            .frame(height: 316)
            .overlay {
                if found.isEmpty, !words.isEmpty { Text(verbatim: L("Nothing found")).font(.system(size: 13)).foregroundStyle(palette.secondary.color) }
            }
        }
        .padding(14)
        .frame(width: 300)
        .background(palette.panel.color)
        .onAppear {
            apps.look()
            isSearching = true
        }
    }

    private var found: [InstalledApps.App] {
        let text = words.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? apps.all : apps.all.filter { $0.name.localizedStandardContains(text) }
    }

    private var search: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(palette.secondary.color).accessibilityHidden(true)
            TextField(text: $words, prompt: Text(verbatim: L("Search")).foregroundStyle(palette.secondary.color)) { Text(verbatim: L("Search")) }
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($isSearching)
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(palette.field.color, in: shape)
        .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
    }

    @ViewBuilder private func part(_ title: String, _ list: [InstalledApps.App]) -> some View {
        if !list.isEmpty {
            Heading(title).padding(.horizontal, 6).padding(.top, 6).padding(.bottom, 3)
            ForEach(list) { app in
                let isOn = settings.quitRule.isChosen(app.id)
                Button { settings.quitRule.choose(app.choice, !isOn) } label: {
                    HStack(spacing: 10) {
                        Image(nsImage: apps.icon(app.id)).resizable().interpolation(.high).frame(width: 24, height: 24)
                        Text(verbatim: app.name).font(.system(size: 13, weight: .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Tick(isOn: isOn)
                    }
                }
                .buttonStyle(ListRowStyle())
                .accessibilityLabel(Text(verbatim: app.name))
                .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
            }
        }
    }
}

/// The box to tick at the end of a row.
private struct Tick: View {
    let isOn: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if isOn {
                Circle().fill(palette.on.gradient)
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(palette.onText.color)
            } else {
                Circle().strokeBorder(palette.secondary.color.opacity(0.7), lineWidth: 1.3)
            }
        }
        .frame(width: 19, height: 19)
        .accessibilityHidden(true)
    }
}

/// A row of a list that lights up under the pointer.
private struct ListRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

    private struct Face: View {
        let configuration: Configuration
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            configuration.label
                .padding(.horizontal, 6)
                .frame(height: 36)
                .background { if isHovered || configuration.isPressed { shape.fill((configuration.isPressed ? palette.buttonPressed : palette.button).color) } }
                .focusRing(shape, isFocused)
                .contentShape(shape)
                .onHover { isHovered = $0 }
        }
    }
}
