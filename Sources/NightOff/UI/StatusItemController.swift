// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

/// The moon in the menu bar, there as long as Night Off runs; a cup while Caffeine is on. A click opens the panel,
/// a right click the menu.
@MainActor
final class StatusItemController: NSObject {
    /// How much of the time is shown. macOS silently hides an item that does not fit (next to the camera notch
    /// there is little room), so the text gets shorter until the item becomes visible.
    enum Width: Int { case full, number, sign }

    private let timer: SleepTimer
    private let battery: SleepTimer
    private let caffeine: Caffeine
    private let settings: Settings
    private let panel: PanelController
    private let openWindow: () -> Void
    private let openSettings: () -> Void
    private(set) var item: NSStatusItem?
    private(set) var width = Width.full
    private var shown: (title: String, sign: MenuBarSign?)?
    /// The time of Caffeine changes once a minute.
    private let minute = OneShot()
    /// Even the sign alone is not visible: the whole menu bar is hidden, for example by a full-screen film.
    private var isBarHidden = false
    private var isFitting = false
    private var observer: NSObjectProtocol?
    private var monitor: Any?

    init(timer: SleepTimer, battery: SleepTimer, caffeine: Caffeine, settings: Settings, panel: PanelController,
         openWindow: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.timer = timer
        self.battery = battery
        self.caffeine = caffeine
        self.settings = settings
        self.panel = panel
        self.openWindow = openWindow
        self.openSettings = openSettings
        super.init()
    }

    private var active: SleepTimer? { battery.phase != .idle ? battery : timer.phase != .idle ? timer : nil }

    /// The seconds next to the sign: those of the timer or of Caffeine.
    private var secondsLeft: Int? {
        if let active { return active.phase == .running ? active.secondsLeft : nil }
        return settings.showsCaffeineTime ? caffeine.session?.secondsLeft(at: Date()) : nil
    }

    /// Called when the phase, the seconds, Caffeine, the language or the settings change.
    func update() {
        guard settings.showsInMenuBar else { return remove() }
        if item == nil { create() }
        let isAwake = active == nil && caffeine.isOn, sign: MenuBarSign? = isAwake ? nil : settings.menuBarSign
        let sleeps = active?.kind == .battery || settings.selection.contains(.sleep)
        // The last minute of Caffeine is only "1 min": nobody waits for its end with bated breath.
        let left = secondsLeft.map { settings.menuBarTime.text($0, bySeconds: !isAwake) } ?? active.map { $0.caption(sleeps: sleeps) } ?? ""
        followCaffeine(isAwake && !left.isEmpty)
        // The text changes once a minute, so the menu bar is hardly ever redrawn.
        guard shown?.title != left || shown?.sign != sign || shown == nil else { return }
        if shown == nil || shown?.sign != sign { item?.button?.image = sign.map(AppImages.menuBar) ?? AppImages.cup(height: 15) }
        // Without a text there is always room; the next one begins with the full width.
        if left.isEmpty { width = .full }
        shown = (left, sign)
        let time = secondsLeft.map { L("%@ left", Fmt.menuBar($0, bySeconds: !isAwake)) }
        let words = [isAwake ? L("Caffeine") : nil, time ?? (left.isEmpty ? nil : left)].compactMap { $0 }
        item?.button?.setAccessibilityLabel((["Night Off"] + words).joined(separator: ", "))
        showTitle()
        fit()
    }

    /// The language or the look of the item is another one.
    func redraw() {
        shown = nil
        width = .full
        update()
    }

    /// The next look when another minute of Caffeine is over.
    private func followCaffeine(_ isOn: Bool) {
        guard isOn, let end = caffeine.session?.end else { return minute.cancel() }
        let part = end.timeIntervalSinceNow.truncatingRemainder(dividingBy: 60)
        minute.set(after: (part > 0.01 ? part : part + 60) + 0.02, leeway: 1) { [weak self] in self?.update() }
    }

    /// The user does not want it in the menu bar.
    private func remove() {
        minute.cancel()
        guard let old = item else { return }
        panel.close()
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil
        observer = nil
        item = nil
        shown = nil
        NSStatusBar.system.removeStatusItem(old)
    }

    private func create() {
        let new = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        new.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize(for: .regular), weight: .regular)
        new.button?.target = self
        new.button?.action = #selector(press)
        new.button?.sendAction(on: .leftMouseDown)
        // The button must not see a click that opens the menu: the menu takes the end of the click for itself,
        // and the button would wait for it and hold up the whole app.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated { self?.opensMenu(event) ?? false } ? nil : event
        }
        item = new
        width = .full
        isBarHidden = false
        observer = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: new.button?.window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.visibilityChanged() }
        }
    }

    // MARK: Finding room

    private var isVisible: Bool { item?.button?.window?.occlusionState.contains(.visible) ?? false }

    private func showTitle() {
        let title: String
        switch width {
        case .full: title = shown?.title ?? ""
        case .number: title = shown?.title.isEmpty == false ? secondsLeft.map { Fmt.menuBarNumber($0, bySeconds: active != nil) } ?? "" : ""
        case .sign: title = ""
        }
        item?.button?.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        item?.button?.title = title.isEmpty ? "" : " " + title
    }

    private func fit() {
        guard !isFitting, !isBarHidden else { return }
        isFitting = true
        // macOS places the item a moment after its text has changed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isFitting = false
                guard self.item != nil, !self.isVisible else { return }
                guard let narrower = Width(rawValue: self.width.rawValue + 1) else {
                    self.isBarHidden = true
                    return
                }
                self.width = narrower
                self.showTitle()
                self.fit()
            }
        }
    }

    /// The menu bar is back: try the full text again.
    private func visibilityChanged() {
        guard isBarHidden, isVisible else { return }
        isBarHidden = false
        width = .full
        showTitle()
        fit()
    }

    // MARK: Clicks

    private func opensMenu(_ event: NSEvent) -> Bool {
        guard let window = item?.button?.window, event.window === window,
              event.type == .rightMouseDown || event.modifierFlags.contains(.control) else { return false }
        showMenu()
        return true
    }

    @objc private func press() {
        let event = NSApp.currentEvent
        guard let button = item?.button, let window = button.window else { return }
        var sign = window.convertToScreen(button.convert(button.bounds, to: nil))
        var screen = window.screen
        // Every display has its own moon: the panel opens under the one that was clicked.
        let mouse = NSEvent.mouseLocation
        if event?.type == .leftMouseDown, let clicked = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }), clicked != screen {
            sign = CGRect(x: mouse.x, y: clicked.visibleFrame.maxY, width: 0, height: 0)
            screen = clicked
        }
        guard let screen = screen ?? NSScreen.main else { return }
        panel.toggle(under: sign, on: screen)
    }

    private func showMenu() {
        panel.close()
        let menu = NSMenu()
        menu.userInterfaceLayoutDirection = Loc.isRightToLeft ? .rightToLeft : .leftToRight
        menu.addItem(withTitle: L("Open Window"), action: #selector(open), keyEquivalent: "").target = self
        menu.addItem(withTitle: L("Settings…"), action: #selector(showSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Quit Night Off"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
        // With a menu of its own the item would open it at every click.
        item?.menu = menu
        item?.button?.performClick(nil)
        item?.menu = nil
    }

    @objc private func open() { openWindow() }
    @objc private func showSettings() { openSettings() }
}
