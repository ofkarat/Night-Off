// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import Combine
import SwiftUI

// What changes every second. It is drawn past SwiftUI: there a new text lays the whole window out again,
// and a countdown that is only looked at would keep the processor busy all evening.

/// Where the text comes from.
enum LiveSource {
    /// The whole seconds left of a timer.
    case countdown(Countdown, (Int) -> NSAttributedString)
    /// The time of day.
    case clock((Date) -> NSAttributedString)
}

/// A text that changes every second. It takes the place it is given and does not ask for more.
struct LiveText: NSViewRepresentable {
    let source: LiveSource
    var isLeading = false

    func makeNSView(context: Context) -> LiveTextView { LiveTextView() }
    func updateNSView(_ view: LiveTextView, context: Context) {
        view.isLeading = isLeading
        view.source = source
    }

    /// One of the parts may have a color of its own.
    static func line(_ text: String, size: CGFloat, weight: NSFont.Weight, tone: Tone, accent: (part: String, tone: Tone)? = nil) -> NSAttributedString {
        let line = NSMutableAttributedString(string: text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight), .foregroundColor: tone.native,
        ])
        if let accent {
            let range = (text as NSString).range(of: accent.part, options: .backwards)
            if range.location != NSNotFound { line.addAttribute(.foregroundColor, value: accent.tone.native, range: range) }
        }
        return line
    }
}

/// Beats at every whole second or minute, as long as its window can be seen.
class BeatingView: NSView {
    /// Nil: it does not beat.
    var step: TimeInterval? { nil }
    /// The minutes are counted from here.
    var origin: Date { Date(timeIntervalSinceReferenceDate: 0) }
    private var ticker: Timer?
    private var observer: NSObjectProtocol?

    func beat(_ now: Date) {}

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = window.map {
            NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: $0, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.start() }
            }
        }
        start()
    }

    func start() {
        ticker?.invalidate()
        ticker = nil
        guard let step, let window else { return }
        let now = Date()
        beat(now)
        guard window.occlusionState.contains(.visible) else { return }
        let part = now.timeIntervalSince(origin).truncatingRemainder(dividingBy: step)
        let next = Timer(timeInterval: step - (part < 0 ? part + step : part) + 0.005, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.start() }
        }
        next.tolerance = 0.02
        RunLoop.main.add(next, forMode: .common)
        ticker = next
    }
}

/// Draws its content anew when the minute changes, as long as the window can be seen.
struct EveryMinute<Content: View>: View {
    /// The minutes are counted from here; nil: those of the clock.
    var origin: Date?
    @ViewBuilder let content: (Date) -> Content
    @UIState private var now = Date()

    var body: some View {
        // Drawn for another reason in between: with the time of now.
        content(max(now, Date())).background(Beat(origin: origin) {
            // The first beat comes right after the page has been drawn: that would be the same page once more.
            if $0.timeIntervalSince(now) > 1 { now = $0 }
        })
    }

    private struct Beat: NSViewRepresentable {
        let origin: Date?
        let action: (Date) -> Void

        func makeNSView(context: Context) -> MinuteView { MinuteView() }
        func updateNSView(_ view: MinuteView, context: Context) {
            view.action = action
            guard view.start != origin else { return }
            view.start = origin
            view.start()
        }
    }
}

private final class MinuteView: BeatingView {
    var start: Date?
    var action: ((Date) -> Void)?
    override var step: TimeInterval? { 60 }
    override var origin: Date { start ?? super.origin }
    /// Not while SwiftUI is still at work on the window.
    override func beat(_ now: Date) { DispatchQueue.main.async { [self] in action?(now) } }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class LiveTextView: BeatingView {
    var isLeading = false
    var source: LiveSource? { didSet { listen() } }
    private var text = NSAttributedString()
    private var subscription: AnyCancellable?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    /// Clicks belong to what lies under the text.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // MARK: Changing

    private func listen() {
        subscription = nil
        if case .countdown(let countdown, let text) = source { subscription = countdown.$seconds.sink { [weak self] in self?.show(text($0)) } }
        start()
    }

    override var step: TimeInterval? { if case .clock = source { return 1 } else { return nil } }
    override func beat(_ now: Date) { if case .clock(let text) = source { show(text(now)) } }

    private func show(_ new: NSAttributedString) {
        guard new != text else { return }
        text = new
        needsDisplay = true
    }

    // MARK: Drawing

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard text.length > 0, bounds.width > 0, let context = NSGraphicsContext.current?.cgContext else { return }
        let line = NSMutableAttributedString(attributedString: text)
        let style = NSMutableParagraphStyle()
        style.alignment = isLeading ? .natural : .center
        style.baseWritingDirection = Loc.isRightToLeft && isLeading ? .rightToLeft : .natural
        line.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: line.length))
        var room = bounds.size
        var size = line.boundingRect(with: NSSize(width: room.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin]).size
        // Too long for its place: smaller.
        let scale = min(1, room.height / max(size.height, 1))
        if scale < 0.99 {
            let whole = line.size()
            let factor = min(1, room.width / whole.width)
            context.translateBy(x: (room.width - room.width / factor * factor) / 2, y: 0)
            context.scaleBy(x: factor, y: factor)
            room = NSSize(width: room.width / factor, height: room.height / factor)
            size = whole
        }
        line.draw(with: NSRect(x: 0, y: (room.height - size.height) / 2, width: room.width, height: size.height), options: [.usesLineFragmentOrigin])
    }
}

/// The ring of the countdown: a full circle at the beginning, nothing at the end.
struct CountdownRing: NSViewRepresentable {
    let timer: SleepTimer
    let tones: [Tone]
    let isStill: Bool

    func makeNSView(context: Context) -> CountdownRingView { CountdownRingView() }
    func updateNSView(_ view: CountdownRingView, context: Context) { view.follow(timer, tones: tones, isStill: isStill) }
}

final class CountdownRingView: NSView {
    private static let line: CGFloat = 14
    private let gradient = CAGradientLayer()
    private let arc = CAShapeLayer()
    private var subscription: AnyCancellable?
    private var end: Date?
    private var isStill = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(gradient)
        gradient.mask = arc
        arc.fillColor = nil
        arc.strokeColor = .black
        arc.lineWidth = Self.line
        arc.lineCap = .round
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func follow(_ timer: SleepTimer, tones: [Tone], isStill: Bool) {
        self.isStill = isStill
        quietly { gradient.colors = tones.map(\.native.cgColor) }
        subscription = timer.countdown.$seconds.sink { [weak self, weak timer] in self?.show($0, of: timer?.active) }
    }

    /// Follows the whole seconds shown inside, so the ring changes only once a second.
    private func show(_ seconds: Int, of active: ActiveTimer?) {
        let total = active.map { $0.end.timeIntervalSince($0.start) } ?? 0
        let left = total > 0 ? min(max(Double(seconds) / total, 0), 1) : 0
        // The round end of the line would leave a dot.
        let isExtended = end != nil && active != nil && end != active?.end
        end = active?.end
        guard isExtended, !isStill else { return quietly { arc.strokeEnd = left; arc.isHidden = left == 0 } }
        let move = CABasicAnimation(keyPath: "strokeEnd")
        move.fromValue = arc.presentation()?.strokeEnd ?? arc.strokeEnd
        move.duration = 0.4
        move.timingFunction = CAMediaTimingFunction(name: .easeOut)
        quietly { arc.strokeEnd = left; arc.isHidden = left == 0 }
        arc.add(move, forKey: "strokeEnd")
    }

    private func quietly(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        let side = min(bounds.width, bounds.height), inset = Self.line / 2
        guard side > Self.line else { return }
        quietly {
            gradient.frame = bounds
            arc.frame = bounds
            gradient.startPoint = CGPoint(x: 0.5, y: 1 - inset / side)
            gradient.endPoint = CGPoint(x: 0.5, y: inset / side)
            // From the top, clockwise.
            let path = CGMutablePath()
            path.addArc(center: CGPoint(x: bounds.midX, y: bounds.midY), radius: side / 2 - inset, startAngle: .pi / 2, endAngle: .pi / 2 - 2 * .pi, clockwise: true)
            arc.path = path
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        quietly { gradient.contentsScale = scale; arc.contentsScale = scale }
    }
}
