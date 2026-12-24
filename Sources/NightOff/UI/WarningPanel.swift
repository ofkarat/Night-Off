// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// A small plate in the corner of the screen: the warning before sleep, and where the app has gone. It floats above
/// full-screen video in any program and on any desktop, never takes the keyboard focus and makes no sound: the user may already be asleep.
@MainActor
final class PlateController<Content: View> {
    private let settings: Settings
    private let content: () -> Content
    /// One per display: the film may be on any of them.
    private(set) var panels: [NSPanel] = []
    private var observer: NSObjectProtocol?
    private let end = OneShot()

    init(settings: Settings, content: @escaping () -> Content) {
        self.settings = settings
        self.content = content
    }

    var isShown: Bool { !panels.isEmpty }

    /// "seconds": the plate leaves by itself.
    func show(for seconds: TimeInterval? = nil) {
        guard panels.isEmpty else { return }
        place(fading: true)
        if let seconds { end.set(after: seconds, leeway: 0.5) { [weak self] in self?.hide() } }
        // A display may be connected or taken away while the plate is on.
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isShown else { return }
                self.panels.forEach { $0.orderOut(nil) }
                self.panels = []
                self.place(fading: false)
            }
        }
    }

    func hide(fading: Bool = true) {
        end.cancel()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        let old = panels
        panels = []
        for panel in old { if fading { fade(panel, to: 0) { panel.orderOut(nil) } } else { panel.orderOut(nil) } }
    }

    private func place(fading: Bool) {
        for screen in NSScreen.screens {
            let panel = makePanel()
            let area = screen.visibleFrame
            let x = Loc.isRightToLeft ? area.minX + 24 : area.maxX - panel.frame.width - 24
            panel.setFrameOrigin(NSPoint(x: x, y: area.maxY - panel.frame.height - 24))
            panels.append(panel)
            panel.alphaValue = fading ? 0 : 1
            // Orders the panel in without making the app active.
            panel.orderFrontRegardless()
            if fading { fade(panel, to: 1) }
        }
    }

    private func fade(_ panel: NSPanel, to alpha: CGFloat, then done: (() -> Void)? = nil) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            panel.alphaValue = alpha
            done?()
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.6
            panel.animator().alphaValue = alpha
        } completionHandler: { done?() }
    }

    private func makePanel() -> NSPanel {
        let panel = QuietPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isFloatingPanel = true
        // After isFloatingPanel, which sets a level of its own. Above full-screen video of any program.
        panel.level = .screenSaver
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.animationBehavior = .none
        panel.isMovableByWindowBackground = true
        panel.title = "Night Off"
        let view = FirstClickHostingView(rootView: Themed(settings: settings, content: content))
        panel.contentView = view
        panel.setContentSize(view.fittingSize)
        return panel
    }
}

private final class QuietPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The buttons work with the first click, although the panel never becomes key.
private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The color and the shape of all plates.
private struct PlateFace: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        content
            .padding(16)
            .background(palette.panel.color, in: shape)
            .overlay(shape.strokeBorder(palette.line.color, lineWidth: 1))
    }
}

/// The moon at the beginning of a plate.
private struct PlateSign: View {
    @Environment(\.palette) private var palette
    var body: some View { Image(nsImage: AppImages.moon(height: 19)).foregroundStyle(palette.accent.color).accessibilityHidden(true) }
}

/// Before sleep: how much time is left, and the way to stay awake.
struct WarningView: View {
    let timer: SleepTimer
    let settings: Settings
    var charge = 0
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PlateSign()
                // The widest digits keep the place, so that the plate does not change its size.
                Text(verbatim: line(width))
                    .font(.system(size: 14, weight: .medium))
                    .monospacedDigit()
                    .fixedSize()
                    .hidden()
                    .overlay {
                        LiveText(source: .countdown(timer.countdown) {
                            let time = Fmt.plainCountdown($0)
                            return LiveText.line(line(time), size: 14, weight: .medium, tone: palette.text, accent: (time, palette.accent))
                        }, isLeading: true)
                    }
            }
            .accessibilityElement(children: .ignore)
            .modifier(LineForVoiceOver(countdown: timer.countdown, line: line))
            HStack(spacing: 8) {
                if timer.kind == .user {
                    Button { timer.extend() } label: { Text(verbatim: Fmt.plusWords(900)) }
                }
                Button { timer.cancel() } label: { Text(verbatim: L("Cancel")) }
            }
            .buttonStyle(ChipButtonStyle(height: 32))
        }
        .frame(minWidth: 248)
        .modifier(PlateFace())
        .fixedSize()
    }

    private var width: String { timer.secondsLeft >= 600 ? "00:00" : "0:00" }

    /// "The Mac will fall asleep in 1:00".
    private func line(_ time: String) -> String {
        switch timer.kind {
        case .battery: return L("Charge %1$@. The Mac will fall asleep in %2$@", Fmt.percent(charge), time)
        case .user: return settings.selection.contains(.sleep) ? L("The Mac will fall asleep in %@", time) : L("Goes off in %@", time)
        }
    }
}

/// The icon has left the Dock for the first time: nobody should think that the app is gone. A click opens the settings.
struct NoticeView: View {
    let open: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 10) {
                PlateSign()
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: L("I am up here, in the menu bar")).font(.system(size: 14, weight: .medium))
                    Text(verbatim: L("The icon has left the Dock so as not to be in the way. You can choose otherwise: General, the red button."))
                        .font(.system(size: 12.5))
                        .foregroundStyle(palette.secondary.color)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: 290)
            .modifier(PlateFace())
        }
        .buttonStyle(.plain)
    }
}

private struct LineForVoiceOver: ViewModifier {
    let countdown: Countdown
    let line: (String) -> String
    @UIState private var left = ""

    func body(content: Content) -> some View {
        content
            .accessibilityLabel(Text(verbatim: line(left)))
            .onReceive(countdown.$seconds) { left = Fmt.plainCountdown($0) }
    }
}
