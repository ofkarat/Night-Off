// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The "Caffeine" section: the cup is the button, the ring around it shows how much is left.
struct CaffeinePage: View {
    @ObservedObject var caffeine: Caffeine
    @ObservedObject var lid: ClosedLid
    @ObservedObject var settings: Settings
    let hasLid: Bool
    /// A sleep timer runs: Caffeine would take its place.
    let hasTimer: Bool
    let explainLid: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            EveryMinute(origin: caffeine.session?.end) { now in state(now) }
            Spacer(minLength: 0)
            Card {
                Heading(L("For how long")).padding(.bottom, 9)
                ButtonGrid(list: settings.caffeineButtons + [0], title: Self.title, isSelected: { settings.caffeineTime == $0 }) { seconds in
                    settings.caffeineTime = seconds
                    // At once, and counted from this minute.
                    if caffeine.isOn { caffeine.start(seconds: seconds) }
                }
            }
            .padding(.bottom, 12)
            Card(padding: 0) {
                VStack(spacing: 0) {
                    row(L("Keep the display on too"), "display", isOn: $settings.keepsDisplayOn)
                    if hasLid {
                        Divide()
                        row(L("Stay awake with the lid closed"), "laptopcomputer", note: obstacle, isOn: Binding(get: { settings.staysAwakeShut }, set: setLid))
                            .disabled(lid.obstacle != nil)
                    }
                }
                .padding(.horizontal, 14)
            }
            .padding(.bottom, 13)
            Button(action: toggle) { Text(verbatim: buttonTitle) }
                .buttonStyle(StartButtonStyle(quiet: caffeine.isOn))
                .keyboardShortcut(.defaultAction)
        }
        .onAppear { lid.refresh() }
    }

    static func title(_ seconds: Int) -> String { seconds == 0 ? L("No limit") : Fmt.brief(seconds) }

    private var buttonTitle: String { caffeine.isOn ? L("Enough caffeine") : hasTimer ? L("Turn on instead of the timer") : L("Start Caffeine") }

    private func toggle() { if caffeine.isOn { caffeine.stop() } else { caffeine.start(seconds: settings.caffeineTime) } }

    // MARK: The cup

    private func state(_ now: Date) -> some View {
        VStack(spacing: 0) {
            ZStack {
                if let session = caffeine.session {
                    Circle().stroke(palette.ringTrack.color, lineWidth: 10).padding(5)
                    Circle().trim(from: 0, to: session.partLeft(at: now))
                        .rotation(.degrees(-90))
                        .stroke(palette.ring.gradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .padding(5)
                        // The time goes round clockwise in every language.
                        .environment(\.layoutDirection, .leftToRight)
                }
                Button(action: toggle) { CupSign(size: 53) }
                    .buttonStyle(CupButtonStyle(isOn: caffeine.isOn))
                    .accessibilityLabel(Text(verbatim: L("Caffeine")))
                    .accessibilityValue(Text(verbatim: title + ". " + subtitle(now)))
                    .accessibilityAddTraits(caffeine.isOn ? [.isToggle, .isSelected] : .isToggle)
            }
            .frame(width: 182, height: 182)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: caffeine.isOn)
            Text(verbatim: title)
                .font(.system(size: 20, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 13)
            Text(verbatim: subtitle(now))
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(palette.accent.color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
    }

    private var title: String { caffeine.isOn ? L("The Mac is awake") : L("The Mac may fall asleep") }

    private func subtitle(_ now: Date) -> String {
        guard let session = caffeine.session else { return L("Press the cup and it will change its mind") }
        guard let end = session.end, let left = session.secondsLeft(at: now) else { return L("Until you say when") }
        return L("%1$@ left, until %2$@", Fmt.duration(max(left, 60)), Fmt.time(end, seconds: false))
    }

    // MARK: The switches

    private func row(_ title: String, _ symbol: String, note: String? = nil, isOn: Binding<Bool>) -> some View {
        SettingsRow(title: title, note: note, sign: { SignTile { Image(systemName: symbol).font(.system(size: 13, weight: .medium)) } }) {
            Toggle(isOn: isOn) { Text(verbatim: title) }.toggleStyle(ThemeToggleStyle())
        }
        // The same height with a note and without it.
        .frame(height: 52)
    }

    private var obstacle: String? {
        switch lid.obstacle {
        case .lowCharge: return L("The charge is low: plug the Mac in")
        case .heat: return L("The Mac is too hot")
        case nil: return nil
        }
    }

    private func setLid(_ isOn: Bool) {
        if isOn, !lid.hasPermission { explainLid() } else { settings.staysAwakeShut = isOn }
    }
}

private struct CupButtonStyle: ButtonStyle {
    let isOn: Bool
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isOn: isOn) }

    private struct Face: View {
        let configuration: Configuration
        let isOn: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isFocused) private var isFocused
        @UIState private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle((isOn ? palette.onText : palette.secondary).color)
                .frame(width: 140, height: 140)
                .background {
                    if isOn {
                        Circle().fill(palette.on.gradient).brightness(configuration.isPressed ? -0.07 : isHovered ? 0.035 : 0)
                    } else {
                        Circle().fill((configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color)
                        Circle().strokeBorder(palette.line.color, lineWidth: 1)
                    }
                }
                .focusRing(Circle(), isFocused)
                .contentShape(Circle())
                .onHover { isHovered = $0 }
        }
    }
}

/// Before the first time: what a closed lid means, and why macOS will ask for the password.
struct LidSheet: View {
    let settings: Settings
    let lid: ClosedLid
    let close: () -> Void
    /// The window of macOS for the password is open.
    @UIState private var isAsking = false
    @Environment(\.palette) private var palette

    var body: some View {
        SheetFace(width: 348) {
            Text(verbatim: L("Stay awake with the lid closed")).font(.system(size: 17, weight: .bold)).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: L("While Caffeine is on, the Mac will go on working even with the lid closed."))
                Text(verbatim: L("macOS allows this only to an administrator, so it will ask for the password once. Night Off gets permission for this one thing. It can be removed in Settings, General."))
                    .foregroundStyle(palette.secondary.color)
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.accent.color).accessibilityHidden(true)
                    Text(verbatim: L("Do not put a working MacBook in a bag: it gets hot. At a low charge and when the Mac overheats, this mode turns itself off."))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.button.color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .font(.system(size: 13))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)
            HStack(spacing: 10) {
                Button(action: close) { Text(verbatim: L("Cancel")) }
                    .buttonStyle(ChipButtonStyle(height: 34, wide: false, bordered: true))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(action: ask) { Text(verbatim: L("Continue")) }
                    .buttonStyle(StartButtonStyle(height: 34, wide: false))
                    .keyboardShortcut(.defaultAction)
            }
            .disabled(isAsking)
            .padding(.top, 18)
        }
    }

    private func ask() {
        isAsking = true
        Task { @MainActor in
            // A refusal leaves the switch as it was.
            if await lid.allow() { settings.staysAwakeShut = true }
            close()
        }
    }
}
