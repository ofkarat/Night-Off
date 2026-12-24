// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

// The controls of all windows, drawn in the colors of the theme. Each one has all its states:
// usual, under the pointer, pressed, chosen, inactive and with the keyboard focus.

// MARK: - Surfaces

/// A card with one part of a window.
struct Card<Content: View>: View {
    var padding: CGFloat = 13
    /// Takes all the height there is.
    var fills = false
    var isRed = false
    @ViewBuilder var content: () -> Content
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fills ? .infinity : nil, alignment: .leading)
            .background((isRed ? palette.redCard : palette.card).color, in: shape)
            .overlay(shape.strokeBorder((isRed ? palette.redLine : palette.line).color, lineWidth: 1))
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 16, style: .continuous) }
}

/// The small heading of a card or of a part of the settings.
struct Heading: View {
    let text: String
    @Environment(\.palette) private var palette

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(palette.secondary.color)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A line between the rows of a card.
struct Divide: View {
    @Environment(\.palette) private var palette
    var body: some View { palette.line.color.frame(height: 1).accessibilityHidden(true) }
}

// MARK: - Keyboard focus

/// The ring around the control the keyboard works with.
private struct FocusRing<S: InsettableShape>: ViewModifier {
    let shape: S
    let isOn: Bool
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content.overlay {
            if isOn { shape.inset(by: -3).stroke(palette.accent.color, lineWidth: 2) }
        }
    }
}

extension View {
    func focusRing<S: InsettableShape>(_ shape: S, _ isOn: Bool) -> some View { modifier(FocusRing(shape: shape, isOn: isOn)) }
}

// MARK: - Buttons

/// "Start", and the main button of a page or a sheet.
struct StartButtonStyle: ButtonStyle {
    var height: CGFloat = 46
    /// False: as wide as its text.
    var wide = true
    /// The same button for the way back: "Enough caffeine".
    var quiet = false

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, height: height, wide: wide, quiet: quiet) }

    private struct Face: View {
        let configuration: Configuration
        let height: CGFloat
        let wide: Bool
        let quiet: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: wide ? 15.5 : 13.5, weight: .semibold))
                .foregroundStyle((!isEnabled ? palette.secondary : quiet ? palette.text : palette.onText).color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, wide ? 8 : 24)
                .frame(maxWidth: wide ? .infinity : nil, minHeight: height)
                .background {
                    if isEnabled, !quiet {
                        Capsule().fill(palette.start.gradient)
                            .brightness(configuration.isPressed ? -0.07 : isHovered ? 0.035 : 0)
                    } else {
                        Capsule().fill((configuration.isPressed ? palette.buttonPressed : isHovered && isEnabled ? palette.buttonHover : palette.button).color)
                    }
                }
                .overlay { if quiet || palette.increased { Capsule().strokeBorder(palette.line.color, lineWidth: 1) } }
                .focusRing(Capsule(), isFocused)
                .contentShape(Capsule())
                .onHover { isHovered = $0 }
        }
    }
}

/// Quick choices and all the smaller buttons.
struct ChipButtonStyle: ButtonStyle {
    var selected = false
    var height: CGFloat = 34
    /// False: as wide as its text.
    var wide = true
    var bordered = false
    var isRed = false
    /// The room at both ends of the text.
    var margin: CGFloat?

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, selected: selected, height: height, wide: wide, bordered: bordered, isRed: isRed, margin: margin ?? (wide ? 8 : 15))
    }

    private struct Face: View {
        let configuration: Configuration
        let selected: Bool
        let height: CGFloat
        let wide: Bool
        let bordered: Bool
        let isRed: Bool
        let margin: CGFloat
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        /// While there is nothing to press, it is as gray as the others.
        private var isAlert: Bool { isRed && isEnabled }

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle((isAlert ? palette.onRed : selected ? palette.onText : isEnabled ? palette.text : palette.secondary).color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, margin)
                .frame(maxWidth: wide ? .infinity : nil, minHeight: height)
                .background {
                    if isAlert {
                        Capsule().fill(palette.red.color).brightness(configuration.isPressed ? -0.09 : isHovered ? -0.04 : 0)
                    } else if selected {
                        Capsule().fill(palette.on.gradient).brightness(configuration.isPressed ? -0.07 : isHovered ? 0.04 : 0)
                    } else {
                        Capsule().fill(fill.color)
                    }
                }
                .overlay { if bordered || palette.increased { Capsule().strokeBorder(palette.line.color, lineWidth: 1) } }
                .focusRing(Capsule(), isFocused)
                .contentShape(Capsule())
                .onHover { isHovered = $0 }
        }

        private var fill: Tone {
            guard isEnabled else { return palette.button }
            return configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button
        }
    }
}

/// Round buttons with a sign: the settings, the days, the links.
struct RoundButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    var selected = false
    /// What is switched off has a dimmer sign.
    var isSwitch = false

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, size: size, selected: selected, isSwitch: isSwitch) }

    private struct Face: View {
        let configuration: Configuration
        let size: CGFloat
        let selected: Bool
        let isSwitch: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle((selected ? palette.onText : isEnabled && !isSwitch ? palette.text : palette.secondary).color)
                .opacity(isEnabled ? 1 : isSwitch ? 0.4 : 0.55)
                .frame(width: size, height: size)
                .background {
                    if selected {
                        Circle().fill(palette.on.gradient).brightness(configuration.isPressed ? -0.07 : isHovered ? 0.04 : 0)
                    } else {
                        Circle().fill((!isEnabled ? palette.button : configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color)
                    }
                }
                .overlay { if palette.increased { Circle().strokeBorder(palette.line.color, lineWidth: 1) } }
                .focusRing(Circle(), isFocused)
                .contentShape(Circle())
                .onHover { isHovered = $0 }
        }
    }
}

/// A button that is only a word or a sign: "Now", "Restore defaults", the cross of a row.
struct WordButtonStyle: ButtonStyle {
    var tone: KeyPath<Palette, Tone> = \.accent

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, tone: tone) }

    private struct Face: View {
        let configuration: Configuration
        let tone: KeyPath<Palette, Tone>
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle((isEnabled ? isHovered ? palette.text : palette[keyPath: tone] : palette.secondary).color)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .focusRing(RoundedRectangle(cornerRadius: 4, style: .continuous), isFocused)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 && isEnabled }
        }
    }
}

/// A whole row that can be pressed: it lights up under the pointer.
struct RowButtonStyle: ButtonStyle {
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

// MARK: - Switches

/// Two or more choices side by side: "Sleep | Caffeine".
struct Segments<Value: Hashable>: View {
    let label: String
    let choices: [(value: Value, title: String)]
    /// Nil: none of them.
    @Binding var selection: Value?
    @Environment(\.palette) private var palette

    init(label: String, choices: [(value: Value, title: String)], selection: Binding<Value?>) {
        self.label = label
        self.choices = choices
        _selection = selection
    }

    init(label: String, choices: [(value: Value, title: String)], selection: Binding<Value>) {
        self.init(label: label, choices: choices, selection: Binding<Value?>(get: { selection.wrappedValue }, set: { if let new = $0 { selection.wrappedValue = new } }))
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.value) { choice in
                Button { selection = choice.value } label: { Text(verbatim: choice.title) }
                    .buttonStyle(SegmentStyle(selected: selection == choice.value))
                    .accessibilityAddTraits(selection == choice.value ? .isSelected : [])
            }
        }
        .padding(3)
        .background(palette.track.color, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.line.color, lineWidth: palette.theme.isDark || palette.increased ? 1 : 0))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: label))
    }

    private struct SegmentStyle: ButtonStyle {
        let selected: Bool
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, selected: selected) }
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                .foregroundStyle((selected || isHovered ? palette.text : palette.secondary).color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background {
                    if selected {
                        Capsule().fill(palette.trackSelected.color)
                            .shadow(color: .black.opacity(palette.theme.isDark ? 0 : 0.14), radius: 1.5, y: 1)
                    }
                }
                .opacity(configuration.isPressed && !selected ? 0.7 : 1)
                .focusRing(Capsule(), isFocused)
                .contentShape(Capsule())
                .onHover { isHovered = $0 }
        }
    }
}

/// The switch of a row in the settings.
struct ThemeToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: { EmptyView() }
            .buttonStyle(Face(isOn: configuration.isOn))
            .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }

    private struct Face: ButtonStyle {
        let isOn: Bool
        func makeBody(configuration: Configuration) -> some View { Knob(isOn: isOn, isPressed: configuration.isPressed) }
    }

    private struct Knob: View {
        let isOn: Bool
        let isPressed: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @UIState private var isHovered = false

        var body: some View {
            Capsule()
                .fill((isOn ? palette.on : [palette.switchOff]).gradient)
                .brightness(isPressed ? -0.07 : isHovered && isEnabled ? 0.03 : 0)
                .overlay { if !isOn || palette.increased { Capsule().strokeBorder(palette.line.color, lineWidth: 1) } }
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white)
                        .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                        .padding(2.5)
                }
                .frame(width: 38, height: 22)
                .opacity(isEnabled ? 1 : 0.45)
                .focusRing(Capsule(), isFocused)
                .contentShape(Capsule())
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isOn)
                .onHover { isHovered = $0 }
        }
    }
}

// MARK: - Slider

/// A slider in the colors of the theme: with the mouse, and with the arrows of the keyboard.
struct ThemeSlider: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    /// How the value is said aloud.
    let spoken: (Int) -> String
    @Environment(\.palette) private var palette
    @Environment(\.layoutDirection) private var direction
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var isFocused: Bool
    private static let knob: CGFloat = 18, line: CGFloat = 5

    var body: some View {
        GeometryReader { area in
            let room = area.size.width - Self.knob
            let share = CGFloat(value - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                Capsule().fill(palette.switchOff.color).frame(height: Self.line)
                Capsule().fill(palette.on.gradient).frame(width: room * share + Self.knob / 2, height: Self.line)
                Circle().fill(.white)
                    .shadow(color: .black.opacity(0.3), radius: 1.5, y: 0.5)
                    .overlay { if palette.increased { Circle().strokeBorder(palette.line.color, lineWidth: 1) } }
                    .frame(width: Self.knob, height: Self.knob)
                    .focusRing(Circle(), isFocused)
                    .offset(x: room * share)
            }
            .frame(maxHeight: .infinity)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                // The place of the mouse is always counted from the left.
                var part = (drag.location.x - Self.knob / 2) / max(1, room)
                if direction == .rightToLeft { part = 1 - part }
                set(range.lowerBound + Int((min(max(part, 0), 1) * CGFloat(range.upperBound - range.lowerBound)).rounded()))
            })
        }
        .frame(height: 28)
        .focusable(true, interactions: .activate)
        .focused($isFocused)
        .focusEffectDisabled()
        .onMoveCommand { move in
            switch move {
            case .left: set(value + (direction == .rightToLeft ? 1 : -1))
            case .right: set(value + (direction == .rightToLeft ? -1 : 1))
            case .down: set(value - 1)
            case .up: set(value + 1)
            default: break
            }
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { Double(value) }, set: { set(Int($0.rounded())) }), in: Double(range.lowerBound)...Double(range.upperBound), step: 1) { Text(verbatim: label) }
                .accessibilityValue(Text(verbatim: spoken(value)))
        }
    }

    private func set(_ new: Int) {
        let new = min(max(new, range.lowerBound), range.upperBound)
        if new != value { value = new }
    }
}

// MARK: - Pop-up list

/// A list that opens under its current value.
struct PopUp<Value: Hashable>: View {
    let label: String
    let choices: [(value: Value, title: String)]
    @Binding var selection: Value
    @Environment(\.palette) private var palette
    @UIState private var isHovered = false

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                ForEach(choices, id: \.value) { Text(verbatim: $0.title).tag($0.value) }
            } label: { Text(verbatim: label) }
                .pickerStyle(.inline)
                .labelsHidden()
        } label: {
            HStack(spacing: 7) {
                Text(verbatim: choices.first { $0.value == selection }?.title ?? "")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold))
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PopUpStyle())
        .fixedSize()
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: choices.first { $0.value == selection }?.title ?? ""))
    }

    private struct PopUpStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            configuration.label
                .foregroundStyle(palette.text.color)
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background((configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color, in: shape)
                .overlay { if palette.increased { shape.strokeBorder(palette.line.color, lineWidth: 1) } }
                .focusRing(shape, isFocused)
                .contentShape(shape)
                .onHover { isHovered = $0 }
        }
    }
}
