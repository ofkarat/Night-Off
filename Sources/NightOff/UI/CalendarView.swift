// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The month that opens from the date: today and 30 days ahead can be chosen.
struct CalendarView: View {
    let selected: Date
    let choose: (Date) -> Void
    @UIState private var month: Date
    @Environment(\.palette) private var palette

    private let calendar = Loc.calendar
    private let now: Date
    private static let cell: CGFloat = 32

    init(selected: Date, now: Date = Date(), choose: @escaping (Date) -> Void) {
        self.selected = selected
        self.now = now
        self.choose = choose
        _month = UIState(initialValue: Self.firstDay(of: selected, Loc.calendar))
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                turn("chevron.backward", L("Previous month"), -1)
                Spacer(minLength: 6)
                Text(verbatim: title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                turn("chevron.forward", L("Next month"), 1)
            }
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                GridRow {
                    ForEach(0..<7, id: \.self) { index in
                        Text(verbatim: weekdays[index])
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.secondary.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(width: Self.cell, height: 20)
                    }
                }
                .accessibilityHidden(true)
                ForEach(weeks, id: \.self) { week in
                    GridRow {
                        ForEach(week, id: \.self) { day in cell(day) }
                    }
                }
            }
        }
        .padding(12)
        .background(palette.panel.color)
    }

    private func cell(_ day: Date) -> some View {
        let inMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
        let isAllowed = ClockChoice.isAllowed(day, now: now, calendar: calendar)
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        return Button { choose(day) } label: {
            Text(verbatim: day.formatted(Date.FormatStyle(locale: Loc.locale, calendar: calendar).day(.defaultDigits)).filter(\.isNumber))
        }
        .buttonStyle(DayStyle(isSelected: isSelected, isToday: calendar.isDate(day, inSameDayAs: now), size: Self.cell))
        .disabled(!isAllowed)
        .opacity(inMonth ? 1 : 0)
        .allowsHitTesting(inMonth)
        .accessibilityHidden(!inMonth)
        .accessibilityLabel(Text(verbatim: Fmt.day(day)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func turn(_ symbol: String, _ title: String, _ months: Int) -> some View {
        let target = calendar.date(byAdding: .month, value: months, to: month) ?? month
        let first = Self.firstDay(of: now, calendar)
        let last = Self.firstDay(of: calendar.date(byAdding: .day, value: Schedule.daysAhead, to: now) ?? now, calendar)
        return Button { month = target } label: {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
        }
        .buttonStyle(RoundButtonStyle(size: 26))
        .disabled(target < first || target > last)
        .help(title)
        .accessibilityLabel(Text(verbatim: title))
    }

    // MARK: The month

    private static func firstDay(of date: Date, _ calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    private var title: String {
        Fmt.capitalized(month.formatted(Date.FormatStyle(locale: Loc.locale, calendar: calendar).month(.wide).year()))
    }

    private var weekdays: [String] {
        let names = calendar.shortStandaloneWeekdaySymbols
        return (0..<7).map { names[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    /// Six weeks always, so that the panel does not change its size.
    private var weeks: [[Date]] {
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        return (0..<6).map { week in
            (0..<7).compactMap { calendar.date(byAdding: .day, value: week * 7 + $0 - lead, to: month) }
        }
    }

    private struct DayStyle: ButtonStyle {
        let isSelected: Bool
        let isToday: Bool
        let size: CGFloat
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isSelected: isSelected, isToday: isToday, size: size) }
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        let isToday: Bool
        let size: CGFloat
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: isSelected || isToday ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle((isSelected ? palette.onText : isToday ? palette.accent : isEnabled ? palette.text : palette.secondary).color)
                .opacity(isEnabled ? 1 : 0.5)
                .frame(width: size, height: 28)
                .background {
                    if isSelected {
                        Capsule().fill(palette.on.gradient)
                    } else if isEnabled, isHovered || configuration.isPressed {
                        Capsule().fill((configuration.isPressed ? palette.buttonPressed : palette.buttonHover).color)
                    }
                }
                .focusRing(Capsule(), isFocused)
                .contentShape(Capsule())
                .onHover { isHovered = $0 }
        }
    }
}
