// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The "Sleep" section: the date, the time, the quick buttons and the actions.
struct SleepPage: View {
    @ObservedObject var timer: SleepTimer
    @ObservedObject var caffeine: Caffeine
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits

    var body: some View {
        // The page goes along with the clock by minutes; the seconds change by themselves.
        EveryMinute { now in page(now) }
    }

    private func page(_ now: Date) -> some View {
        let actions = limits.possible(settings.selection)
        let target = settings.target(now: now)
        let hint = settings.actions.order.isEmpty ? L("Put an action back in Settings") : L("Choose at least one action")
        return VStack(spacing: 12) {
            TimeCards(settings: settings, now: now)
            if !settings.actions.order.isEmpty {
                Card {
                    Heading(L("When the time is up")).padding(.bottom, 11)
                    ActionCircles(settings: settings, limits: limits, room: 322)
                    ActionLine(actions: actions).padding(.top, 9)
                }
            }
            VStack(spacing: 13) {
                SummaryLine(settings: settings, actions: actions, noActions: hint, now: now)
                Button(action: start) { Text(verbatim: caffeine.isOn ? L("Start instead of Caffeine") : L("Start")) }
                    .buttonStyle(StartButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(target == nil || actions.isEmpty)
                    .help(actions.isEmpty ? hint : target == nil ? L("Set the time") : "")
            }
            .padding(.top, 3)
        }
    }

    private func start() {
        guard !limits.possible(settings.selection).isEmpty, let target = settings.target(now: Date()) else {
            // The chosen moment has passed since the page was drawn: now it says so.
            settings.objectWillChange.send()
            return
        }
        timer.start(end: target, isExact: true, actions: settings.selection)
    }
}

/// "The Mac will fall asleep today at 20:22, in 1 h 30 min", or what is still missing.
private struct SummaryLine: View {
    let settings: Settings
    let actions: [NightAction]
    /// What to do when no action is chosen.
    let noActions: String
    let now: Date
    @Environment(\.palette) private var palette

    var body: some View {
        let target = actions.isEmpty ? nil : settings.target(now: now)
        let hasPassed = !actions.isEmpty && settings.clock.result(now: now, calendar: Loc.calendar).hasPassed
        Text(verbatim: target.map(text) ?? (actions.isEmpty ? noActions : hasPassed ? L("This time has already passed") : L("Set the time")))
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle((target == nil && !hasPassed ? palette.secondary : palette.accent).color)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            // A smaller text must not move the cards.
            .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18)
    }

    private func text(_ target: Date) -> String {
        let calendar = Calendar.current
        let isToday = calendar.isDate(target, inSameDayAs: now)
        let isTomorrow = calendar.date(byAdding: .day, value: 1, to: now).map { calendar.isDate(target, inSameDayAs: $0) } ?? false
        let time = Fmt.time(target, seconds: false), day = Fmt.day(target, short: true)
        guard actions.contains(.sleep) else {
            if isToday { return L("Goes off today at %@", time) }
            if isTomorrow { return L("Goes off tomorrow at %@", time) }
            return L("Goes off on %1$@ at %2$@", day, time)
        }
        let left = Fmt.duration(Int(target.timeIntervalSince(now).rounded(.up)))
        if isToday { return L("The Mac will fall asleep today at %1$@, in %2$@", time, left) }
        if isTomorrow { return L("The Mac will fall asleep tomorrow at %1$@, in %2$@", time, left) }
        return L("The Mac will fall asleep on %1$@ at %2$@, in %3$@", day, time, left)
    }
}

/// Up to six buttons, three in a row.
struct ButtonGrid: View {
    let list: [Int]
    let title: (Int) -> String
    var isSelected: (Int) -> Bool = { _ in false }
    var isEnabled: (Int) -> Bool = { _ in true }
    let action: (Int) -> Void

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(QuickButtons.rows(list), id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { seconds in
                        Button { action(seconds) } label: { Text(verbatim: title(seconds)) }
                            .buttonStyle(ChipButtonStyle(selected: isSelected(seconds)))
                            .disabled(!isEnabled(seconds))
                            .accessibilityAddTraits(isSelected(seconds) ? .isSelected : [])
                    }
                    // A row of one or two buttons keeps the width of the others.
                    ForEach(row.count..<3, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
            }
        }
    }
}

/// The date, the time and the quick buttons.
private struct TimeCards: View {
    @ObservedObject var settings: Settings
    let now: Date
    @UIState private var showsCalendar = false
    @Environment(\.palette) private var palette

    private var calendar: Calendar { Loc.calendar }

    var body: some View {
        dateCard(settings.clock.result(now: now, calendar: calendar).date)
        // It takes the room the other cards leave, with the digits in the middle.
        Card(fills: true) {
            HStack {
                Heading(L("Time"))
                Spacer()
                Button { settings.clock.reset() } label: { Text(verbatim: L("Now")).font(.system(size: 12.5, weight: .semibold)) }
                    .buttonStyle(WordButtonStyle())
            }
            Spacer(minLength: 2)
            TimeFields(hour: part(\.hour), minute: part(\.minute), second: part(\.second), twelveHours: !Fmt.is24Hour, isLive: settings.clock.isLive)
            Spacer(minLength: 0)
        }
        if !settings.buttons.isEmpty {
            Card {
                Heading(L("Quick choice")).padding(.bottom, 12)
                ButtonGrid(list: settings.buttons, title: Fmt.plus, isEnabled: { settings.clock.canAdd($0, now: now, calendar: calendar) }) {
                    settings.clock.add($0, now: Date(), calendar: calendar)
                }
            }
        }
    }

    private func part(_ path: WritableKeyPath<ClockChoice.Time, Int>) -> Binding<Int> {
        Binding(get: { settings.clock.shownTime(now: Date(), calendar: calendar)[keyPath: path] },
                set: { value in
                    var time = settings.clock.shownTime(now: Date(), calendar: calendar)
                    // The first change takes the time off the running clock: nobody wants its seconds.
                    if settings.clock.isLive, path != \.second { time.second = 0 }
                    time[keyPath: path] = value
                    settings.clock.setTime(time)
                })
    }

    private func dateCard(_ date: Date) -> some View {
        Card(padding: 9) {
            HStack(spacing: 6) {
                turn("chevron.backward", L("Previous day"), -1)
                Button { showsCalendar = true } label: {
                    VStack(spacing: 1) {
                        Text(verbatim: Fmt.day(date))
                            .font(.system(size: 15.5, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let name = dayName(date) {
                            Text(verbatim: name).font(.system(size: 12, weight: .medium)).foregroundStyle(palette.accent.color)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 38)
                }
                .buttonStyle(DateButtonStyle())
                .accessibilityLabel(Text(verbatim: L("Date")))
                .accessibilityValue(Text(verbatim: Fmt.day(date)))
                .popover(isPresented: $showsCalendar, arrowEdge: .bottom) {
                    CalendarView(selected: date, now: now) { day in
                        settings.clock.setDay(day, now: Date(), calendar: calendar)
                        showsCalendar = false
                    }
                    // The arrow of the panel gets the same color.
                    .background(palette.panel.color.padding(-40))
                }
                turn("chevron.forward", L("Next day"), 1)
            }
            .padding(.horizontal, 4)
        }
    }

    private func turn(_ symbol: String, _ title: String, _ days: Int) -> some View {
        Button { settings.clock.move(days: days, now: Date(), calendar: calendar) } label: {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
        }
        .buttonStyle(RoundButtonStyle(size: 32))
        .disabled(!settings.clock.canMove(days: days, now: now, calendar: calendar))
        .help(title)
        .accessibilityLabel(Text(verbatim: title))
    }

    private func dayName(_ date: Date) -> String? {
        if calendar.isDate(date, inSameDayAs: now) { return L("Today") }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) else { return nil }
        return L("Tomorrow")
    }

    private struct DateButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

        private struct Face: View {
            let configuration: Configuration
            @Environment(\.palette) private var palette
            @Environment(\.isFocused) private var isFocused
            @UIState private var isHovered = false

            var body: some View {
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                configuration.label
                    .background { if isHovered || configuration.isPressed { shape.fill((configuration.isPressed ? palette.buttonPressed : palette.button).color) } }
                    .focusRing(shape, isFocused)
                    .contentShape(shape)
                    .onHover { isHovered = $0 }
            }
        }
    }
}
