// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// Typing, arrows and scrolling for a two-digit number. Pure logic, the same for all number fields.
struct NumberEntry: Equatable {
    let range: ClosedRange<Int>
    /// Digits typed since the field was entered.
    private(set) var typed = ""

    init(range: ClosedRange<Int>) { self.range = range }

    /// The new value after a digit. "7" and "5" in a field up to 59 cannot be 75: the second digit begins a new number.
    mutating func type(_ digit: Int) -> Int {
        let width = String(range.upperBound).count
        let whole = typed + String(digit)
        if typed.count < width, let number = Int(whole), number <= range.upperBound {
            typed = whole
        } else {
            typed = String(digit)
        }
        return min(max(Int(typed) ?? 0, range.lowerBound), range.upperBound)
    }

    mutating func forget() { typed = "" }

    /// Goes round: after the last number comes the first.
    func step(_ value: Int, by amount: Int) -> Int {
        let count = range.count
        return range.lowerBound + (((value - range.lowerBound + amount) % count) + count) % count
    }
}

/// A focusable number: digits, ▲▼, scrolling over it, Tab goes on to the next one.
struct NumberField: View {
    enum Size {
        /// With arrows and a caption; in the panel; in a row of the settings.
        case large, medium, small

        fileprivate var height: CGFloat { self == .large ? 60 : self == .medium ? 37 : 28 }
    }

    let title: String
    let range: ClosedRange<Int>
    @Binding var value: Int
    var size = Size.large
    var width: CGFloat?
    var format: ((Int) -> String)?
    /// Takes the keyboard as soon as it appears.
    var startsFocused = false
    /// The number goes along with the clock.
    var live: ((Date) -> Int)?
    @Environment(\.palette) private var palette
    @FocusState private var isFocused: Bool
    @UIState private var entry: NumberEntry
    @UIState private var isHovered = false

    init(title: String, range: ClosedRange<Int>, value: Binding<Int>, size: Size = .large, width: CGFloat? = nil,
         format: ((Int) -> String)? = nil, startsFocused: Bool = false, live: ((Date) -> Int)? = nil) {
        self.title = title
        self.range = range
        _value = value
        self.size = size
        self.width = width
        self.format = format
        self.startsFocused = startsFocused
        self.live = live
        _entry = UIState(initialValue: NumberEntry(range: range))
    }

    var body: some View {
        face
            .background(ScrollReader { step($0) })
            .contentShape(shape)
            .focusable(true, interactions: .edit)
            .focused($isFocused)
            .focusEffectDisabled()
            .onTapGesture { isFocused = true }
            .onHover { isHovered = $0 }
            .onAppear { if startsFocused { isFocused = true } }
            .onChange(of: isFocused) { entry.forget() }
            .onKeyPress(phases: [.down, .repeat], action: press)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: format?(value) ?? String(value)))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: size == .small ? 8 : size == .medium ? 11 : 14, style: .continuous) }

    @ViewBuilder private var face: some View {
        switch size {
        case .large:
            HStack(spacing: 2) {
                digits.frame(maxWidth: .infinity)
                VStack(spacing: 2) {
                    arrow("chevron.up", 1)
                    arrow("chevron.down", -1)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 6)
            .frame(width: width, height: size.height)
            .modifier(FieldSurface(shape: shape, isFocused: isFocused, isHovered: isHovered))
        case .medium, .small:
            Text(verbatim: format?(value) ?? String(value))
                .font(.system(size: size == .medium ? 17 : 13, weight: size == .medium ? .semibold : .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 4)
                .frame(maxWidth: size == .medium ? .infinity : nil)
                .frame(width: size == .medium ? nil : width ?? 44, height: size.height)
                .modifier(FieldSurface(shape: shape, isFocused: isFocused, isHovered: isHovered))
        }
    }

    @ViewBuilder private var digits: some View {
        if let live {
            LiveText(source: .clock { LiveText.line(String(format: "%02d", live($0)), size: 33, weight: .semibold, tone: palette.text) })
        } else {
            Text(verbatim: String(format: "%02d", value))
                .font(.system(size: 33, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func arrow(_ symbol: String, _ amount: Int) -> some View {
        Button {
            isFocused = true
            step(amount)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 22, height: 21)
                .contentShape(Rectangle())
        }
        .buttonStyle(WordButtonStyle(tone: \.secondary))
        .buttonRepeatBehavior(.enabled)
        .focusable(false)
        .accessibilityHidden(true)
    }

    private func step(_ amount: Int) {
        entry.forget()
        value = entry.step(value, by: amount)
    }

    private func press(_ key: KeyPress) -> KeyPress.Result {
        guard key.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
        switch key.key {
        case .upArrow: step(1)
        case .downArrow: step(-1)
        case .delete, .deleteForward:
            entry.forget()
            value = range.lowerBound
        default:
            // Digits of other scripts count too: an Arabic or Hindi keyboard types its own.
            guard key.characters.count == 1, let digit = key.characters.first?.wholeNumberValue, (0...9).contains(digit) else { return .ignored }
            value = entry.type(digit)
        }
        return .handled
    }
}

private struct FieldSurface: ViewModifier {
    let shape: RoundedRectangle
    let isFocused: Bool
    let isHovered: Bool
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .background(palette.field.color, in: shape)
            .overlay {
                if isFocused {
                    shape.inset(by: -1).stroke(palette.accent.color, lineWidth: 2)
                } else if isHovered || palette.increased {
                    shape.strokeBorder(palette.line.color, lineWidth: 1)
                }
            }
    }
}

/// Counts the turns of the wheel or of the fingers over a view.
private struct ScrollReader: NSViewRepresentable {
    let step: (Int) -> Void

    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ view: Catcher, context: Context) { view.step = step }
    static func dismantleNSView(_ view: Catcher, coordinator: ()) { view.stop() }

    final class Catcher: NSView {
        var step: ((Int) -> Void)?
        private var monitor: Any?
        private var rest: CGFloat = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                MainActor.assumeIsolated { self?.take(event) ?? false } ? nil : event
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        private func take(_ event: NSEvent) -> Bool {
            guard let window, event.window === window, bounds.contains(convert(event.locationInWindow, from: nil)) else { return false }
            // The number stops together with the fingers.
            guard event.momentumPhase.isEmpty else { return true }
            if event.phase == .began { rest = 0 }
            // Fingers or the wheel moving up make the number bigger, whatever the scrolling direction in the settings is.
            let delta = event.isDirectionInvertedFromDevice ? -event.scrollingDeltaY : event.scrollingDeltaY
            if event.hasPreciseScrollingDeltas {
                rest += delta
                let steps = (rest / 12).rounded(.towardZero)
                rest -= steps * 12
                if steps != 0 { step?(Int(steps)) }
            } else if delta != 0 {
                step?(delta > 0 ? 1 : -1)
            }
            return true
        }
    }
}

/// Three large fields: hours, minutes, seconds. The digits go from left to right in every language.
struct TimeFields: View {
    @Binding var hour: Int
    @Binding var minute: Int
    @Binding var second: Int
    /// With a 12-hour clock: the hours are 1…12 and the half of the day has a field of its own.
    var twelveHours = false
    /// The time goes along with the clock.
    var isLive = false
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            field(L("hours"), hourValue, twelveHours ? 1...12 : 0...23)
            colon
            field(L("minutes"), $minute, 0...59)
            colon
            field(L("seconds"), $second, 0...59, live: isLive ? { Loc.calendar.component(.second, from: $0) } : nil)
            if twelveHours {
                HalfOfDay(hour: $hour).padding(.leading, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var width: CGFloat { twelveHours ? 76 : 88 }

    private func field(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, live: ((Date) -> Int)? = nil) -> some View {
        VStack(spacing: 6) {
            NumberField(title: title, range: range, value: value, width: width, live: live)
            Text(verbatim: title)
                .font(.system(size: 12))
                .foregroundStyle(palette.secondary.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: width)
                .accessibilityHidden(true)
        }
    }

    private var colon: some View {
        VStack(spacing: 7) {
            Circle().frame(width: 4.5, height: 4.5)
            Circle().frame(width: 4.5, height: 4.5)
        }
        .foregroundStyle(palette.secondary.color)
        .frame(width: twelveHours ? 14 : 20, height: NumberField.Size.large.height)
        .accessibilityHidden(true)
    }

    /// 0…23 on the inside, 1…12 in the field.
    private var hourValue: Binding<Int> {
        guard twelveHours else { return $hour }
        return Binding(get: { hour % 12 == 0 ? 12 : hour % 12 },
                       set: { hour = $0 % 12 + (hour >= 12 ? 12 : 0) })
    }

    private struct HalfOfDay: View {
        @Binding var hour: Int
        @Environment(\.palette) private var palette

        var body: some View {
            VStack(spacing: 4) {
                half(Loc.calendar.amSymbol, isOn: hour < 12) { hour %= 12 }
                half(Loc.calendar.pmSymbol, isOn: hour >= 12) { hour = hour % 12 + 12 }
            }
            .frame(width: 46, height: NumberField.Size.large.height)
        }

        private func half(_ title: String, isOn: Bool, _ choose: @escaping () -> Void) -> some View {
            Button(action: choose) { Text(verbatim: title).font(.system(size: 12, weight: .medium)) }
                .buttonStyle(ChipButtonStyle(selected: isOn, height: 28, margin: 3))
                .accessibilityAddTraits(isOn ? .isSelected : [])
        }
    }
}
