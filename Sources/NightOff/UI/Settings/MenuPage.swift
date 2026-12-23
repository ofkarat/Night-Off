// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The sign in the menu bar and the panel under it. The panel is put together from blocks; a picture next to them
/// shows at once what comes out.
struct MenuPage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits

    var body: some View {
        GeometryReader { area in
            if area.size.width >= 620 {
                HStack(alignment: .top, spacing: 20) {
                    ScrollView(.vertical) { MenuBuilder(settings: settings).padding(.leading, 26).padding(.top, 6).padding(.bottom, 24) }
                    MenuStage(settings: settings, limits: limits)
                        .frame(width: 270, height: max(area.size.height - 30, 100))
                        .padding(.top, 6)
                        .padding(.trailing, 26)
                }
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 18) {
                        MenuBuilder(settings: settings)
                        MenuStage(settings: settings, limits: limits).frame(height: settings.showsInMenuBar ? 470 : 130)
                    }
                    .modifier(PageMargins())
                }
            }
        }
    }
}

// MARK: - The choices

private struct MenuBuilder: View {
    @ObservedObject var settings: Settings
    /// The block whose times are being chosen.
    @UIState private var edited: PanelBlock?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    row(L("Show in the menu bar"), L("Sleep and Caffeine in one click, without the window"), $settings.showsInMenuBar)
                    if settings.showsInMenuBar {
                        Divide()
                        VStack(alignment: .leading, spacing: 9) {
                            Text(verbatim: L("Icon")).font(.system(size: 13, weight: .medium))
                            signs
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 11)
                        Divide()
                        SettingsRow(title: L("Time next to the icon")) {
                            PopUp(label: L("Time next to the icon"), choices: MenuBarTime.allCases.map { ($0, $0 == .none ? L("Do not show") : $0.text(5040)) }, selection: $settings.menuBarTime)
                        }
                        if settings.menuBarTime != .none {
                            Divide()
                            row(L("Time of Caffeine too"), nil, $settings.showsCaffeineTime)
                        }
                    }
                }
                .padding(.horizontal, 14)
            }
            if settings.showsInMenuBar { panel }
        }
    }

    private func row(_ title: String, _ note: String?, _ isOn: Binding<Bool>) -> some View {
        SettingsRow(title: title, note: note) { Toggle(isOn: isOn) { Text(verbatim: title) }.toggleStyle(ThemeToggleStyle()) }
    }

    private var signs: some View {
        HStack(spacing: 8) {
            ForEach(Array(MenuBarSign.allCases.enumerated()), id: \.element) { index, sign in
                Button { settings.menuBarSign = sign } label: { MenuBarSignView(sign: sign) }
                    .buttonStyle(SignStyle(isSelected: settings.menuBarSign == sign))
                    .accessibilityLabel(Text(verbatim: L("Icon") + " \(index + 1)"))
                    .accessibilityAddTraits(settings.menuBarSign == sign ? .isSelected : [])
            }
        }
    }

    // MARK: The panel

    @ViewBuilder private var panel: some View {
        Part(title: L("Ready-made layouts")) {
            Segments(label: L("Ready-made layouts"), choices: [(PanelLayout.Scheme.quick, L("Quick")), (.usual, L("Standard")), (.full, L("Full"))],
                     selection: Binding<PanelLayout.Scheme?>(get: { settings.panel.scheme }, set: { if let new = $0 { settings.panel.choose(new) } }))
        }
        Part(title: L("Blocks")) {
            Card(padding: 0) {
                ReorderRows(ids: settings.panel.order, name: \.title, move: { settings.panel.move(from: $0, to: $1) }) { line($0) }
            }
            Text(verbatim: L("Drag a block to change the order. Click a block with buttons to choose their times."))
                .font(.system(size: 11.5))
                .foregroundStyle(palette.secondary.color)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
        Part(title: L("Look")) {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    SettingsRow(title: L("Theme")) {
                        PopUp(label: L("Theme"), choices: [(String?.none, L("Same as the app"))] + Theme.all.map { ($0.id, $0.name()) }, selection: $settings.panel.theme)
                    }
                    Divide()
                    row(L("Show when it ends"), L("The time under every button"), $settings.panel.showsEnds)
                    Divide()
                    row(L("Name and buttons at the top"), nil, $settings.panel.hasHeader)
                }
                .padding(.horizontal, 14)
            }
        }
    }

    private func line(_ block: PanelBlock) -> some View {
        let isLast = !settings.panel.canTurnOff(block), isOn = settings.panel.on.contains(block)
        return HStack(spacing: 10) {
            if block.hasTimes {
                Button { edited = block } label: { face(block, isOn) }
                    .buttonStyle(BlockStyle())
                    .accessibilityLabel(Text(verbatim: block.title))
                    .accessibilityValue(Text(verbatim: times(block).joined(separator: Fmt.comma)))
                    .popover(isPresented: Binding(get: { edited == block }, set: { if !$0, edited == block { edited = nil } }), arrowEdge: .bottom) {
                        TimesEditor(settings: settings, block: block).background(palette.panel.color.padding(-40))
                    }
            } else {
                face(block, isOn)
            }
            Toggle(isOn: Binding(get: { isOn }, set: { settings.panel.set(block, $0) })) { Text(verbatim: block.title) }
                .toggleStyle(ThemeToggleStyle())
                .disabled(isLast)
                .help(isLast ? L("The last block stays") : "")
        }
        .frame(minHeight: 50)
    }

    private func face(_ block: PanelBlock, _ isOn: Bool) -> some View {
        HStack(spacing: 11) {
            SignTile { sign(block) }.opacity(isOn ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: block.title).font(.system(size: 13, weight: .medium)).foregroundStyle((isOn ? palette.text : palette.secondary).color)
                if block.hasTimes {
                    Flow(gap: 4) { ForEach(times(block), id: \.self) { TimePill(text: $0) } }
                } else if let note = note(block) {
                    Text(verbatim: note).font(.system(size: 11.5)).foregroundStyle(palette.secondary.color)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 9)
    }

    private func times(_ block: PanelBlock) -> [String] { settings.panel.times(block).map { Fmt.brief($0) } }

    @ViewBuilder private func sign(_ block: PanelBlock) -> some View {
        switch block {
        case .sleepIn: symbol("moon")
        case .ownTime: symbol("hourglass")
        case .atTime: symbol("clock")
        case .caffeine: CupSign(size: 15)
        case .caffeineFor: symbol("timer")
        case .actions: symbol("checklist")
        case .now: symbol("moon.zzz")
        }
    }

    private func symbol(_ name: String) -> some View { Image(systemName: name).font(.system(size: 14, weight: .medium)) }

    private func note(_ block: PanelBlock) -> String? {
        switch block {
        case .now: return L("With five seconds to change your mind")
        case .actions: return L("The buttons “When the time is up”")
        default: return nil
        }
    }

    /// A choice of an icon.
    private struct SignStyle: ButtonStyle {
        let isSelected: Bool
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isSelected: isSelected) }

        private struct Face: View {
            let configuration: Configuration
            let isSelected: Bool
            @Environment(\.palette) private var palette
            @Environment(\.isFocused) private var isFocused
            @UIState private var isHovered = false

            var body: some View {
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                configuration.label
                    .foregroundStyle((isSelected ? palette.accent : palette.text).color)
                    .frame(maxWidth: 58, minHeight: 36)
                    .background((configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color, in: shape)
                    .overlay { if isSelected { shape.inset(by: 1).stroke(palette.accent.color, lineWidth: 2) } }
                    .focusRing(shape, isFocused)
                    .contentShape(shape)
                    .onHover { isHovered = $0 }
            }
        }
    }

    /// The row lights up under the pointer: it can be pressed.
    private struct BlockStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

        private struct Face: View {
            let configuration: Configuration
            @Environment(\.palette) private var palette
            @Environment(\.isFocused) private var isFocused
            @UIState private var isHovered = false

            var body: some View {
                let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
                configuration.label
                    .background { if isHovered || configuration.isPressed { shape.fill((configuration.isPressed ? palette.buttonPressed : palette.button).color).padding(.vertical, 3).padding(.horizontal, -4) } }
                    .focusRing(shape, isFocused)
                    .contentShape(shape)
                    .onHover { isHovered = $0 }
            }
        }
    }
}

/// A time of a button in the list of the blocks.
private struct TimePill: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.secondary.color)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .frame(height: 19)
            .overlay(Capsule().strokeBorder(palette.line.color, lineWidth: 1))
    }
}

/// Puts its parts in rows, as many in each as fit.
struct Flow: Layout {
    var gap: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = places(subviews, proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, places(subviews, bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), proposal: ProposedViewSize(place.size))
        }
    }

    private func places(_ subviews: Subviews, _ width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        return subviews.map { view in
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += height + gap
                height = 0
            }
            defer { x += size.width + gap }
            height = max(height, size.height)
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}

struct MenuBarSignView: View {
    let sign: MenuBarSign

    var body: some View {
        if let symbol = sign.symbol { Image(systemName: symbol).font(.system(size: 14, weight: .medium)) } else { Image(nsImage: AppImages.moon(height: 16)) }
    }
}

extension PanelBlock {
    var title: String {
        switch self {
        case .sleepIn: return L("Quick sleep")
        case .ownTime: return L("Custom time")
        case .atTime: return L("At a set time")
        case .caffeine: return L("Caffeine")
        case .caffeineFor: return L("Caffeine for a while")
        case .actions: return L("Actions")
        case .now: return L("Fall asleep now")
        }
    }
}

// MARK: - The picture

/// A corner of the screen with the menu bar and the panel, always as a whole.
private struct MenuStage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(spacing: 0) {
            bar
            FitScale(largest: 0.8) {
                PanelView(settings: settings, limits: limits)
                    .environment(\.palette, look)
                    .environment(\.colorScheme, look.theme.isDark ? .dark : .light)
                    .foregroundStyle(look.text.color)
                    .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
            }
            .opacity(settings.showsInMenuBar ? 1 : 0)
            .padding(.horizontal, 8)
            .padding(.top, 7)
            .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Wallpaper())
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
        .allowsHitTesting(false)
        .focusable(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: L("This is how it looks")))
    }

    private var look: Palette { Palette(settings.panelTheme, increased: palette.increased, opaque: palette.opaque) }

    private var bar: some View {
        HStack(spacing: 9) {
            Spacer(minLength: 0)
            if settings.showsInMenuBar {
                HStack(spacing: 4) {
                    MenuBarSignView(sign: settings.menuBarSign)
                    if settings.menuBarTime != .none { Text(verbatim: settings.menuBarTime.text(5040)).monospacedDigit() }
                }
                .padding(.horizontal, 7)
                .frame(height: 21)
                .background(.white.opacity(0.24), in: Capsule())
            }
            Image(systemName: "wifi").font(.system(size: 11.5, weight: .semibold))
            Text(verbatim: Fmt.time(Self.evening, seconds: false)).monospacedDigit()
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.horizontal, 11)
        .frame(height: 29)
        .background(.black.opacity(0.26))
    }

    /// On the picture it is always a quarter to ten.
    private static let evening = Calendar.current.date(bySettingHour: 21, minute: 45, second: 0, of: Date()) ?? Date()

    /// Something calm behind the panel, neither light nor dark.
    private struct Wallpaper: View {
        var body: some View {
            Canvas { context, size in
                let area = CGRect(origin: .zero, size: size)
                context.fill(Path(area), with: .linearGradient(Gradient(colors: [Tone(0x3B5B8C).color, Tone(0x7E6AA8).color, Tone(0xD98C86).color]), startPoint: .zero, endPoint: CGPoint(x: size.width * 0.35, y: size.height)))
                for (row, tone) in [Tone(0x5B5590), Tone(0x443F78), Tone(0x2E2C5C)].enumerated() {
                    let top = size.height * (0.70 + 0.10 * CGFloat(row))
                    context.fill(Path { path in
                        path.move(to: CGPoint(x: 0, y: size.height))
                        for x in stride(from: 0, through: size.width + 8, by: 8) {
                            path.addLine(to: CGPoint(x: x, y: top + 15 * sin(x / 62 + Double(row) * 2.1) + 6 * sin(x / 23 + Double(row))))
                        }
                        path.addLine(to: CGPoint(x: size.width + 8, y: size.height))
                        path.closeSubpath()
                    }, with: .color(tone.color))
                }
            }
        }
    }
}

/// Draws a view smaller, as large as its place allows.
private struct FitScale<Content: View>: View {
    let largest: CGFloat
    @ViewBuilder let content: () -> Content
    @UIState private var size = CGSize(width: 1, height: 1)

    var body: some View {
        GeometryReader { area in
            let scale = min(largest, area.size.width / size.width, area.size.height / size.height)
            content()
                .fixedSize()
                .background(GeometryReader { inner in Color.clear.onChange(of: inner.size, initial: true) { size = inner.size } })
                .scaleEffect(scale, anchor: .top)
                .frame(width: area.size.width, height: area.size.height, alignment: .top)
        }
    }
}

/// One to six times for the buttons of a block.
private struct TimesEditor: View {
    let settings: Settings
    let block: PanelBlock
    @UIState private var rows: [TimeList.Row]
    @Environment(\.palette) private var palette

    init(settings: Settings, block: PanelBlock) {
        self.settings = settings
        self.block = block
        _rows = UIState(initialValue: TimeList.rows(settings.panel.times(block)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Heading(block.title).padding(.leading, 4)
            TimeList(limit: PanelLayout.timesLimit, least: 1, save: { settings.panel.setTimes($0, for: block) }, rows: $rows)
            TimeList.addButton($rows, limit: PanelLayout.timesLimit)
        }
        .padding(14)
        .frame(width: 292)
        .background(palette.panel.color)
    }
}
