// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// What the panel in the menu bar can do.
struct PanelCommands {
    var sleep: (Int) -> Void = { _ in }
    /// Minutes from midnight.
    var sleepAt: (Int) -> Void = { _ in }
    var sleepNow: () -> Void = {}
    var setCaffeine: (Bool) -> Void = { _ in }
    var caffeineFor: (Int) -> Void = { _ in }
    var extendCaffeine: (Int) -> Void = { _ in }
    var openWindow: () -> Void = {}
    var openSettings: () -> Void = {}
}

/// The panel as it is now: usual, with a timer running, or with Caffeine on.
struct LivePanel: View {
    @ObservedObject var timer: SleepTimer
    @ObservedObject var battery: SleepTimer
    @ObservedObject var caffeine: Caffeine
    let settings: Settings
    let limits: ActionLimits
    let commands: PanelCommands

    var body: some View {
        Themed(settings: settings, theme: \.panelTheme) {
            if battery.phase != .idle {
                PanelView(settings: settings, limits: limits, timer: battery, commands: commands)
            } else if timer.phase != .idle {
                PanelView(settings: settings, limits: limits, timer: timer, commands: commands)
            } else {
                PanelView(settings: settings, limits: limits, session: caffeine.session, commands: commands)
            }
        }
    }
}

/// The panel itself. The settings show the same view as a picture.
struct PanelView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    var timer: SleepTimer?
    /// A value, not the Caffeine itself: that is always the same object, and SwiftUI would see no change.
    var session: Caffeine.Session?
    var commands = PanelCommands()
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 316
    static let radius: CGFloat = 20
    fileprivate static let inset: CGFloat = 11
    private static let margin: CGFloat = 12, gap: CGFloat = 8
    private static let room = width - 2 * (margin + inset)

    private var isAwake: Bool { session != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            if settings.panel.hasHeader { header }
            if let timer {
                PanelCard { TimerBlock(timer: timer, settings: settings, limits: limits) }
                if timer.kind == .user {
                    PanelCard { caffeineRow(isOn: false, note: L("Turn on instead of the timer")) }
                }
            } else {
                ForEach(settings.panel.shown(isAwake: isAwake)) { view($0) }
            }
        }
        .padding(Self.margin)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(Backdrop(reserve: reserve))
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
        .background(shape.inset(by: 1).fill(.black).shadow(color: .black.opacity(0.4), radius: 16, y: 8))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isAwake)
    }

    /// How much higher the panel will be with Caffeine on.
    var reserve: CGFloat {
        guard timer == nil, !isAwake else { return 0 }
        return Self.controls + (settings.panel.shown.contains(.caffeine) ? 0 : Self.gap + 2 * Self.inset + Self.rowHeight)
    }

    /// The background is made for the full height from the beginning: when the panel grows, the sky stays as it is and the ground goes along with the lower edge.
    private struct Backdrop: View {
        let reserve: CGFloat

        var body: some View {
            GeometryReader { area in
                let height = area.size.height + reserve
                ThemeBackground.Sky().frame(height: height)
                ThemeBackground.Ground().frame(height: height).offset(y: -reserve)
            }
            .accessibilityHidden(true)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Self.radius, style: .continuous) }

    private var header: some View {
        HStack(spacing: 6) {
            AppTitle(settings: settings, side: 19)
            Spacer()
            round(L("Open Window"), commands.openWindow) { OpenSign() }
            round(L("Settings"), commands.openSettings) { Image(systemName: "gearshape").font(.system(size: 13, weight: .medium)) }
        }
        .padding(.leading, 4)
        .padding(.bottom, 1)
    }

    private func round<Sign: View>(_ title: String, _ action: @escaping () -> Void, @ViewBuilder sign: () -> Sign) -> some View {
        Button(action: action, label: sign)
            .buttonStyle(RoundButtonStyle(size: 28))
            .help(title)
            .accessibilityLabel(Text(verbatim: title))
    }

    // MARK: Blocks

    @ViewBuilder private func view(_ block: PanelBlock) -> some View {
        switch block {
        case .sleepIn:
            PanelCard(title: L("Fall asleep in")) { buttons(settings.panel.times(.sleepIn), commands.sleep) }
                .help(isAwake ? L("Start instead of Caffeine") : "")
        case .ownTime:
            PanelCard(title: L("Custom time")) { OwnTime(settings: settings, sleep: commands.sleep) }
        case .atTime:
            PanelCard(title: L("Fall asleep at")) { OwnClock(settings: settings, sleep: commands.sleepAt) }
        case .now:
            Button(action: commands.sleepNow) {
                HStack(spacing: 8) {
                    Image(systemName: "moon.zzz").font(.system(size: 13, weight: .semibold))
                    Text(verbatim: L("Fall asleep now"))
                }
            }
            .buttonStyle(FallAsleepStyle(wide: true))
        case .caffeine:
            PanelCard {
                EveryMinute(origin: session?.end) { now in
                    VStack(spacing: 0) {
                        caffeineRow(isOn: isAwake, note: session.map { note($0, now) } ?? L("The Mac may fall asleep"))
                        if let session { controls(session, now) }
                    }
                }
            }
        case .caffeineFor:
            PanelCard(title: L("Caffeine for a while")) { buttons(settings.panel.times(.caffeineFor), commands.caffeineFor) }
        case .actions:
            PanelCard(title: L("When the time is up")) { ActionCircles(settings: settings, limits: limits, room: Self.room, size: 33) }
        }
    }

    private func buttons(_ list: [Int], _ action: @escaping (Int) -> Void) -> some View {
        // Four look best as two and two.
        let row = list.count == 4 ? 2 : 3
        let rows = stride(from: 0, to: list.count, by: row).map { Array(list[$0..<min($0 + row, list.count)]) }
        return EveryMinute { now in
            VStack(spacing: 7) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 7) {
                        ForEach(row, id: \.self) { seconds in
                            let end = Fmt.time(now.addingTimeInterval(TimeInterval(seconds)), seconds: false)
                            Button { action(seconds) } label: {
                                VStack(spacing: 1) {
                                    Text(verbatim: Fmt.brief(seconds)).font(.system(size: 13.5, weight: .semibold))
                                    if settings.panel.showsEnds {
                                        Text(verbatim: end).font(.system(size: 11)).foregroundStyle(palette.small.color).monospacedDigit()
                                    }
                                }
                            }
                            .buttonStyle(TimeButtonStyle(height: settings.panel.showsEnds ? 42 : 34))
                            .accessibilityLabel(Text(verbatim: Fmt.brief(seconds) + ", " + end))
                        }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, isOn: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(verbatim: title) }
            .buttonStyle(ChipButtonStyle(selected: isOn, height: Self.chipHeight))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private static let rowHeight: CGFloat = 32, barGap: CGFloat = 10, chipGap: CGFloat = 11, chipHeight: CGFloat = 32
    private static let controls = barGap + TimeBar.height + chipGap + chipHeight

    /// Under the switch while Caffeine is on.
    private func controls(_ session: Caffeine.Session, _ now: Date) -> some View {
        let isEndless = session.end == nil
        return VStack(spacing: Self.chipGap) {
            TimeBar(part: session.partLeft(at: now))
            HStack(spacing: 7) {
                // Without a limit these times become one, otherwise they are added to it.
                ForEach([1800, 3600], id: \.self) { seconds in
                    chip(isEndless ? Fmt.brief(seconds) : Fmt.plus(seconds)) { if isEndless { commands.caffeineFor(seconds) } else { commands.extendCaffeine(seconds) } }
                }
                chip(L("No limit"), isOn: isEndless) { commands.caffeineFor(0) }
            }
        }
        .padding(.top, Self.barGap)
    }

    private func note(_ session: Caffeine.Session, _ now: Date) -> String {
        guard let left = session.secondsLeft(at: now) else { return L("Until you say when") }
        return L("The Mac is awake, %@ left", Fmt.duration(max(left, 60)))
    }

    private func caffeineRow(isOn: Bool, note: String) -> some View {
        HStack(spacing: 11) {
            CupSign(size: 16)
                .foregroundStyle((isOn ? palette.onText : palette.accent).color)
                .frame(width: Self.rowHeight, height: Self.rowHeight)
                .background((isOn ? palette.on : [palette.button]).gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: L("Caffeine")).font(.system(size: 13.5, weight: .semibold))
                Text(verbatim: note).font(.system(size: 12)).foregroundStyle(palette.secondary.color).monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
            Toggle(isOn: Binding(get: { isOn }, set: commands.setCaffeine)) { Text(verbatim: L("Caffeine") + ". " + note) }.toggleStyle(ThemeToggleStyle())
        }
    }
}

/// A block of the panel.
private struct PanelCard<Content: View>: View {
    var title: String?
    @ViewBuilder var content: () -> Content
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            if let title { Heading(title).padding(.leading, 1).padding(.bottom, 8) }
            content()
        }
        .padding(PanelView.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card.color, in: shape)
        // What a growing card has no room for yet.
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
    }
}

/// How much of the time is left, from the full width to nothing.
private struct TimeBar: View {
    static let height: CGFloat = 5
    let part: Double
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { area in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.ringTrack.color)
                Capsule().fill(LinearGradient(colors: palette.ring.colors, startPoint: .leading, endPoint: .trailing)).frame(width: max(5, area.size.width * part))
            }
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }
}

/// The time left, when it ends and the buttons.
private struct TimerBlock: View {
    @ObservedObject var timer: SleepTimer
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    @Environment(\.palette) private var palette

    var body: some View {
        let actions = limits.possible(timer.kind == .battery ? settings.lowBatterySelection : settings.selection)
        let caption = timer.caption(sleeps: actions.contains(.sleep))
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                LiveText(source: .countdown(timer.countdown) { LiveText.line(Fmt.countdown($0), size: 38, weight: .bold, tone: palette.text) })
                    .frame(height: 45)
                Text(verbatim: caption)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.accent.color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .accessibilityElement(children: .ignore)
            .modifier(CountdownForVoiceOver(countdown: timer.countdown, isRunning: timer.phase == .running, caption: caption))
            LiveBar(countdown: timer.countdown, active: timer.active).padding(.top, 10)
            if timer.kind == .battery {
                Text(verbatim: L("Low battery")).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(palette.secondary.color).padding(.top, 9)
            }
            ActionLine(actions: actions).padding(.top, 8)
            if timer.kind == .user {
                HStack(spacing: 7) {
                    ForEach([5, 15, 30], id: \.self) { minutes in
                        Button { timer.extend(minutes: minutes) } label: { Text(verbatim: Fmt.plus(minutes * 60)) }
                    }
                }
                .disabled(timer.phase != .running)
                .buttonStyle(ChipButtonStyle(height: 34))
                .padding(.top, 11)
            }
            Button { timer.cancel() } label: { Text(verbatim: L("Cancel")) }
                .buttonStyle(ChipButtonStyle(height: 34, bordered: true))
                .padding(.top, timer.kind == .user ? 7 : 11)
        }
    }

    /// Moves together with the seconds; nothing around it is laid out again.
    private struct LiveBar: View {
        @ObservedObject var countdown: Countdown
        let active: ActiveTimer?

        var body: some View {
            let whole = active.map { $0.end.timeIntervalSince($0.start) } ?? 0
            TimeBar(part: whole > 0 ? min(max(Double(countdown.seconds) / whole, 0), 1) : 0)
        }
    }
}

/// Hours, minutes and "Fall asleep": after a while.
private struct OwnTime: View {
    @ObservedObject var settings: Settings
    let sleep: (Int) -> Void

    var body: some View {
        HStack(spacing: 7) {
            field(L("hours"), L("h"), 3600, 24)
            field(L("minutes"), L("min"), 60, 60)
            Button { sleep(settings.ownTime) } label: { Text(verbatim: L("Fall asleep")) }
                .buttonStyle(FallAsleepStyle())
                .disabled(settings.ownTime == 0)
        }
    }

    private func field(_ title: String, _ unit: String, _ size: Int, _ count: Int) -> some View {
        NumberField(title: title, range: 0...(count - 1), value: Binding(
            get: { settings.ownTime / size % count },
            set: { settings.ownTime += ($0 - settings.ownTime / size % count) * size }
        ), size: .medium, format: { String(format: "%02d ", $0) + unit })
    }
}

/// Hours, minutes and "Fall asleep": at a time of day.
private struct OwnClock: View {
    @ObservedObject var settings: Settings
    let sleep: (Int) -> Void

    var body: some View {
        HStack(spacing: 7) {
            HStack(spacing: 5) {
                NumberField(title: L("hours"), range: 0...23, value: Binding(get: { settings.ownClock / 60 }, set: { settings.ownClock = $0 * 60 + settings.ownClock % 60 }),
                            size: .medium, format: Self.hour)
                Text(verbatim: ":").font(.system(size: 17, weight: .semibold)).accessibilityHidden(true)
                NumberField(title: L("minutes"), range: 0...59, value: Binding(get: { settings.ownClock % 60 }, set: { settings.ownClock = settings.ownClock / 60 * 60 + $0 }),
                            size: .medium, format: { String(format: "%02d", $0) })
            }
            // The digits of a clock go from left to right in every language.
            .environment(\.layoutDirection, .leftToRight)
            Button { sleep(settings.ownClock) } label: { Text(verbatim: L("Fall asleep")) }.buttonStyle(FallAsleepStyle())
        }
    }

    /// "23", or "11 PM" with a 12-hour clock.
    private static func hour(_ hour: Int) -> String {
        guard !Fmt.is24Hour else { return String(format: "%02d", hour) }
        return String(hour % 12 == 0 ? 12 : hour % 12) + " " + (hour < 12 ? Loc.calendar.amSymbol : Loc.calendar.pmSymbol)
    }
}

/// As high as the fields next to it.
private struct FallAsleepStyle: ButtonStyle {
    /// Takes the whole width of the panel.
    var wide = false
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, wide: wide) }

    private struct Face: View {
        let configuration: Configuration
        let wide: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: wide ? 14 : 11, style: .continuous)
            configuration.label
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle((isEnabled ? palette.onText : palette.secondary).color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 8)
                .frame(minWidth: 77, maxWidth: wide ? .infinity : 104)
                .fixedSize(horizontal: !wide, vertical: false)
                .frame(height: wide ? 40 : 37)
                .background((isEnabled ? palette.start : [palette.button]).gradient.brightness(configuration.isPressed ? -0.07 : isHovered && isEnabled ? 0.035 : 0))
                .clipShape(shape)
                .focusRing(shape, isFocused)
                .contentShape(shape)
                .onHover { isHovered = $0 }
        }
    }
}

/// A time to start with one click.
private struct TimeButtonStyle: ButtonStyle {
    let height: CGFloat
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, height: height) }

    private struct Face: View {
        let configuration: Configuration
        let height: CGFloat
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
            configuration.label
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: height)
                .background((configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color, in: shape)
                .overlay { if isHovered || palette.increased { shape.strokeBorder((palette.increased ? palette.line : palette.accent).color, lineWidth: 1) } }
                .focusRing(shape, isFocused)
                .contentShape(shape)
                .onHover { isHovered = $0 }
        }
    }
}

/// An arrow leaving a square: the panel gives way to the window.
private struct OpenSign: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 5.5, y: 2.2))
            path.addLine(to: CGPoint(x: 3.2, y: 2.2))
            path.addArc(tangent1End: CGPoint(x: 1, y: 2.2), tangent2End: CGPoint(x: 1, y: 4.4), radius: 1.8)
            path.addLine(to: CGPoint(x: 1, y: 9.8))
            path.addArc(tangent1End: CGPoint(x: 1, y: 12), tangent2End: CGPoint(x: 3.2, y: 12), radius: 1.8)
            path.addLine(to: CGPoint(x: 8.6, y: 12))
            path.addArc(tangent1End: CGPoint(x: 10.8, y: 12), tangent2End: CGPoint(x: 10.8, y: 9.8), radius: 1.8)
            path.addLine(to: CGPoint(x: 10.8, y: 7.5))
            path.move(to: CGPoint(x: 5.4, y: 7.6))
            path.addLine(to: CGPoint(x: 12, y: 1))
            path.move(to: CGPoint(x: 8.2, y: 1))
            path.addLine(to: CGPoint(x: 12, y: 1))
            path.addLine(to: CGPoint(x: 12, y: 4.8))
        }
        .stroke(style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round))
        .frame(width: 13, height: 13)
        .accessibilityHidden(true)
    }
}
