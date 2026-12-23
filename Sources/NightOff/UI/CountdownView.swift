// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A running timer in the main window: the ring, and the two buttons.
struct CountdownView: View {
    @ObservedObject var timer: SleepTimer
    @ObservedObject var settings: Settings
    @ObservedObject var limits: ActionLimits
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ring
            VStack(spacing: 3) {
                if timer.kind == .battery {
                    Text(verbatim: L("Low battery")).fontWeight(.semibold)
                }
                ActionLine(actions: actions)
            }
            .font(.system(size: 12.5))
            .foregroundStyle(palette.secondary.color)
            .padding(.top, 32)
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if timer.kind == .user {
                    Button { timer.extend() } label: { Text(verbatim: Fmt.plusWords(900)) }
                        .buttonStyle(ChipButtonStyle(height: 42, bordered: true))
                        .disabled(timer.phase != .running)
                }
                Button { timer.cancel() } label: { Text(verbatim: L("Cancel")) }
                    .buttonStyle(ChipButtonStyle(height: 42, bordered: true))
                    .keyboardShortcut(.cancelAction)
            }
        }
    }

    private var actions: [NightAction] { limits.possible(timer.kind == .battery ? settings.lowBatterySelection : settings.selection) }
    private var caption: String { timer.caption(sleeps: actions.contains(.sleep)) }

    private var ring: some View {
        ZStack {
            Circle().stroke(palette.ringTrack.color, lineWidth: 14).padding(7)
            CountdownRing(timer: timer, tones: palette.ring, isStill: reduceMotion)
            VStack(spacing: 5) {
                LiveText(source: .countdown(timer.countdown) { LiveText.line(Fmt.countdown($0), size: 43, weight: .semibold, tone: palette.text) })
                    .frame(width: 168, height: 51)
                Text(verbatim: caption)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(palette.accent.color)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: 170)
            }
        }
        .frame(width: 222, height: 222)
        .accessibilityElement(children: .ignore)
        .modifier(CountdownForVoiceOver(countdown: timer.countdown, isRunning: timer.phase == .running, caption: caption))
    }
}

extension SleepTimer {
    /// "Sleep at 20:22", or what is happening.
    func caption(sleeps: Bool) -> String {
        guard phase == .running, let active else { return sleeps ? L("Falling asleep…") : L("Performing the actions…") }
        let time = Fmt.time(active.end, seconds: false)
        return sleeps ? L("Sleep at %@", time) : L("Goes off at %@", time)
    }
}

/// The time left in words, for VoiceOver. It changes once a minute, in the last minute once a second.
struct CountdownForVoiceOver: ViewModifier {
    let countdown: Countdown
    let isRunning: Bool
    let caption: String
    @UIState private var left = ""

    func body(content: Content) -> some View {
        content
            .accessibilityLabel(Text(verbatim: L("Time left")))
            .accessibilityValue(Text(verbatim: isRunning ? left + ". " + caption : caption))
            .onReceive(countdown.$seconds.map { Fmt.menuBar($0) }.removeDuplicates()) { left = $0 }
    }
}
