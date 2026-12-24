// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let settings = Settings(defaults: AppPaths.defaults)
    private let limits = ActionLimits()
    private let watcher = SleepWatcher()
    /// The user's timer, and the last minute before sleep on a low charge.
    private let timer = SleepTimer()
    private let battery = SleepTimer(kind: .battery, store: nil)
    private lazy var actions: NightActions = DryRun.isOn ? TrialActions(watcher: watcher) : LiveActions()
    private lazy var restorer = Restorer(actions: actions, watcher: watcher)
    private lazy var routine = NightRoutine(actions: actions, watcher: watcher, restorer: restorer)
    private lazy var quietWatch = QuietWatch(actions: actions)
    private lazy var power: PowerSource = DryRun.batteryFile.map { TrialPowerSource(file: $0) } ?? BatteryPowerSource()
    private var lowBattery = LowBatteryGuard()
    private lazy var caffeine = Caffeine(settings: settings, lock: DryRun.isOn ? TrialWakeLock() : PowerAssertions())
    private lazy var lid = ClosedLid(control: DryRun.isOn ? TrialLid() : MacLid())
    private lazy var updates = UpdateController(defaults: AppPaths.defaults)
    private lazy var places = WindowPlaces(defaults: AppPaths.defaults)
    private lazy var panel = PanelController { [unowned self] in
        LivePanel(timer: timer, battery: battery, caffeine: caffeine, settings: settings, limits: limits, commands: panelCommands)
    }
    private lazy var statusItem = StatusItemController(timer: timer, battery: battery, caffeine: caffeine,
                                                       settings: settings, panel: panel,
                                                       openWindow: { [weak self] in self?.showMainWindow() },
                                                       openSettings: { [weak self] in self?.showSettings(nil) })
    private lazy var warning = PlateController(settings: settings) { [unowned self] in WarningView(timer: timer, settings: settings) }
    private lazy var batteryWarning = PlateController(settings: settings) { [unowned self] in WarningView(timer: battery, settings: settings, charge: power.reading?.level ?? 0) }
    private lazy var notice = PlateController(settings: settings) { [unowned self] in NoticeView { [weak self] in self?.showSettings(.general) } }
    private let mainNavigation = MainNavigation()
    private let navigation = SettingsNavigation()
    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var subscriptions: Set<AnyCancellable> = []
    private var systemLook: NSKeyValueObservation?
    /// The question about quitting, while it waits for an answer.
    private var question: NSAlert?
    private var updateSheet: NSWindow?
    /// Quitting is decided: no more questions.
    private var mayQuit = false
    /// The Mac is about to sleep or to shut down anyway: a closed lid needs nothing more.
    private var isNight = false

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        if ApplicationsMover.offerIfNeeded() {
            quit()
            return
        }
        connect()
        DockIcon.show(settings.icon)
        NSApp.mainMenu = makeMenu()
        lid.recover()
        restorer.restoreAfterCrash()
        timer.restore()
        if let actions = timer.active?.actions { settings.choose(actions) }
        statusItem.update()
        openAtLoginFromNowOn()
        // At login the window comes back only when it was open the last time.
        let isLogin = LoginItem.opened(by: event) || DryRun.opensAtLogin
        if !isLogin { showMainWindow() } else if settings.isWindowOpen { showMainWindow(quietly: true) }
        powerChanged()
        updates.schedule()
        leaveDock()
    }

    /// The first launch from the folder with programs: Night Off opens at login until the user decides otherwise.
    private func openAtLoginFromNowOn() {
        guard !settings.hasSetLoginItem, LoginItem.isAtHome() else { return }
        settings.hasSetLoginItem = true
        if !LoginItem.isOn { LoginItem.set(true) }
    }

    private func connect() {
        timer.routine = { [weak self] in await self?.runRoutine(onLowBattery: false) }
        battery.routine = { [weak self] in await self?.runRoutine(onLowBattery: true) }
        timer.onStart = { [weak self] in self?.caffeine.stop() }
        caffeine.onStart = { [weak self] in
            guard let self else { return }
            // One of the two: awake or asleep.
            self.timer.cancel()
            // A low charge is stronger than Caffeine, also when it has already worked during this discharge.
            self.lowBattery.rearm()
            self.powerChanged()
        }
        lid.onRefused = { [weak self] in self?.explainLid() }
        lid.onOff = { [weak self] in
            guard let self, !self.isNight, self.lid.isShut else { return }
            journal(J("Closed lid: the mode is over and the lid is closed, the Mac goes to sleep"))
            _ = self.actions.sleepNow()
        }
        for one in [timer, battery] {
            one.cancelRoutine = { [weak self] in self?.routine.cancel() }
            one.onMissed = { [weak self] in self?.settings.forgetChoice() }
            one.onEnd = { [weak self] in self?.timerEnded() }
            // In a short background wake with the lid closed the Mac is as good as asleep.
            one.isMacAsleep = { [weak self] in self?.isMacAsleep ?? false }
            one.showsSeconds = { [weak self] in
                guard let self else { return false }
                return self.warning.isShown || self.batteryWarning.isShown || self.panel.isShown || self.mainWindow?.occlusionState.contains(.visible) == true
            }
        }
        watcher.onWake = { [weak self] in
            guard let self else { return }
            self.timer.tick()
            self.battery.tick()
            self.caffeine.look()
            self.powerChanged()
            self.updates.schedule()
        }
        restorer.onDone = { [weak self] in
            self?.refresh()
            self?.offerUpdate(byHand: false)
        }
        power.onChange = { [weak self] in self?.powerChanged() }
        // One thing at a time on the screen: the panel takes the place of the windows.
        panel.onOpen = { [weak self] in
            guard let self else { return }
            self.notice.hide(fading: false)
            for window in self.windows.map(\.window) where window.isVisible { self.putAway(window) }
        }
        panel.onChange = { [weak self] in self?.panelChanged() }
        systemLook = NSApp.observe(\.effectiveAppearance, options: .initial) { [weak self] app, _ in
            MainActor.assumeIsolated {
                let isDark = app.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                if self?.settings.isSystemDark != isDark { self?.settings.isSystemDark = isDark }
            }
        }
        lowBattery.hasWorked = settings.lowBatteryHasWorked
        updates.onFound = { [weak self] byHand in self?.offerUpdate(byHand: byHand) }
        updates.mayReplace = { [weak self] in self?.isIdle ?? false }
        updates.onInstalled = { [weak self] in
            self?.closeUpdate()
            Relaunch.afterQuit(Bundle.main.bundleURL)
            self?.quit()
        }

        // Values arrive before they are stored, so the reaction waits for the next turn of the run loop.
        func react<P: Publisher>(to publisher: P, _ action: @escaping @MainActor (AppDelegate) -> Void) where P.Failure == Never {
            publisher.receive(on: DispatchQueue.main)
                .sink { [weak self] _ in MainActor.assumeIsolated { if let self { action(self) } } }
                .store(in: &subscriptions)
        }
        react(to: timer.$phase.merge(with: battery.$phase)) { $0.refresh() }
        react(to: timer.countdown.$seconds.merge(with: battery.countdown.$seconds, settings.$warning)) { $0.refresh() }
        react(to: settings.$chosen.map { _ in () }.merge(with: settings.$actions.map { _ in () })) { $0.timer.note(actions: $0.settings.selection) }
        react(to: caffeine.$session.map { _ in () }.merge(with: settings.$staysAwakeShut.map { _ in () })) { me in
            me.lid.set(me.caffeine.isOn && me.settings.staysAwakeShut)
            me.statusItem.update()
        }
        react(to: settings.$showsInMenuBar.dropFirst().map { _ in () }.merge(with: settings.$menuBarSign.dropFirst().map { _ in () }, settings.$menuBarTime.dropFirst().map { _ in () },
                                                                            settings.$showsCaffeineTime.dropFirst().map { _ in () })) { $0.statusItem.redraw() }
        react(to: settings.$keepsDisplayOn.dropFirst()) { $0.caffeine.renew() }
        react(to: settings.$language.dropFirst()) { $0.languageChanged() }
        react(to: settings.$icon.dropFirst()) { DockIcon.show($0.settings.icon) }
        react(to: settings.$sleepsOnLowBattery.dropFirst().map { _ in () }.merge(with: settings.$lowBatteryLevel.dropFirst().map { _ in () })) { $0.powerChanged() }
        react(to: navigation.$tab) { $0.settingsWindow?.title = $0.navigation.tab.title }

        let center = NotificationCenter.default
        func observe(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor (AppDelegate) -> Void) {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            }
        }
        observe(center, .NSSystemClockDidChange) { me in
            me.timer.tick()
            me.caffeine.look()
        }
        observe(center, ProcessInfo.thermalStateDidChangeNotification) { $0.powerChanged() }
        observe(center, .NSSystemTimeZoneDidChange) { me in
            NSTimeZone.resetSystemTimeZone()
            me.timer.timeZoneChanged()
            me.redraw()
        }
        // The 12/24-hour clock, the region or the language of the system.
        observe(center, NSLocale.currentLocaleDidChangeNotification) { me in
            Loc.apply(me.settings.language)
            me.languageChanged()
        }
        observe(center, NSApplication.didBecomeActiveNotification) { $0.limits.refresh() }
        // The Dock and the resolution are among it too.
        observe(center, NSApplication.didChangeScreenParametersNotification) { me in
            for (window, kind) in me.windows where window.isVisible && !window.isMiniaturized { me.places.place(window, kind) }
            me.places.displaysChanged()
        }
        observe(DistributedNotificationCenter.default(), SingleInstance.showRequest) { $0.showMainWindow() }
    }

    // MARK: The night

    /// No timer runs and nothing waits to be given back.
    private var isIdle: Bool { timer.phase == .idle && battery.phase == .idle && !routine.isRunning && !restorer.isWaiting }

    private var isMacAsleep: Bool { !DryRun.isOn && (watcher.isAsleep || SystemSleep.isShut && !lid.isOn) }

    private func runRoutine(onLowBattery: Bool) async {
        // The charge is low and the user's timer has run out first: the Mac sleeps in any case.
        let low = onLowBattery || battery.phase == .running
        var wanted = Set(onLowBattery ? settings.lowBatterySelection : settings.selection)
        if low { wanted.insert(.sleep) }
        if onLowBattery, timer.phase == .running {
            journal(J("Low charge: the timer is removed"))
            timer.drop()
        } else if !onLowBattery {
            battery.drop()
        }
        isNight = true
        defer { isNight = false }
        caffeine.stop()
        lid.set(false)
        await lid.settle()
        let outcome = await routine.run(.init(actions: wanted, restoresAfterWake: settings.restoresAfterWake, quits: settings.quitRule))
        if outcome == .wokeUp, wanted.contains(.pause) { quietWatch.start() }
        // What was pressed in the main window was for this night only.
        if outcome != .cancelled { settings.forgetChoice() }
        // The chosen moment is behind: the page goes along with the clock again.
        if !settings.clock.isLive, settings.clock.result(now: Date(), calendar: .current).hasPassed || outcome != .cancelled { settings.clock.reset() }
    }

    private func powerChanged() {
        if lid.look(power.reading, ProcessInfo.processInfo.thermalState) { settings.staysAwakeShut = false }
        // Asleep or on the way there already: another look after waking up.
        guard let reading = power.reading, !isMacAsleep, !routine.isRunning else { return }
        let reaction = lowBattery.look(at: reading, isOn: settings.sleepsOnLowBattery, threshold: settings.lowBatteryLevel)
        settings.lowBatteryHasWorked = lowBattery.hasWorked
        switch reaction {
        case .none: break
        case .warn:
            journal(J("Low charge (%@): the Mac will fall asleep in a minute", Fmt.percent(reading.level, locale: Loc.journalLocale)))
            battery.start(end: Date().addingTimeInterval(60), isExact: false)
        case .callOff:
            guard battery.phase == .running else { break }
            journal(J("The charge is no longer low: sleep is called off"))
            battery.drop()
        }
    }

    // MARK: Menu bar

    private var panelCommands: PanelCommands {
        PanelCommands(
            sleep: { [weak self] in self?.sleep(in: $0) },
            sleepAt: { [weak self] minutes in
                let now = Date()
                self?.sleep(at: Schedule.nextDate(hour: minutes / 60, minute: minutes % 60, after: now, calendar: .current), isExact: true)
            },
            // A few seconds to change one's mind.
            sleepNow: { [weak self] in self?.sleep(in: 5) },
            setCaffeine: { [weak self] isOn in
                guard let self else { return }
                if isOn { self.caffeine.start(seconds: self.settings.caffeineTime) } else { self.caffeine.stop() }
            },
            caffeineFor: { [weak self] seconds in
                guard let self else { return }
                if self.settings.caffeineButtons.contains(seconds) { self.settings.caffeineTime = seconds }
                self.caffeine.start(seconds: seconds)
            },
            extendCaffeine: { [weak self] in self?.caffeine.extend(by: $0) },
            openWindow: { [weak self] in
                self?.panel.close()
                self?.showMainWindow()
            },
            openSettings: { [weak self] in
                self?.panel.close()
                self?.showSettings(nil)
            })
    }

    /// From the panel: at once, with the usual actions unless the panel shows them for choosing.
    private func sleep(in seconds: Int) {
        guard seconds > 0 else { return }
        sleep(at: Date().addingTimeInterval(TimeInterval(seconds)), isExact: false)
    }

    private func sleep(at end: Date, isExact: Bool) {
        guard timer.phase == .idle else { return }
        if !settings.panel.shown.contains(.actions) { settings.forgetChoice() }
        if limits.possible(settings.selection).isEmpty { settings.choose([.sleep]) }
        timer.start(end: end, isExact: isExact, actions: settings.selection)
    }

    private func panelChanged() {
        statusItem.item?.button?.highlight(panel.isShown)
        if panel.isShown { limits.refresh() } else { tidy() }
        timer.tick()
        battery.tick()
    }

    /// Caffeine could not keep the Mac awake with its lid closed: the permission is missing.
    private func explainLid() {
        settings.staysAwakeShut = false
        showMainWindow()
        mainNavigation.section = .caffeine
        mainNavigation.explainsLid = true
    }

    // MARK: Reactions

    private func refresh() {
        statusItem.update()
        let low = battery.phase == .running
        let warn = !low && timer.phase == .running && settings.warning > 0 && timer.secondsLeft <= settings.warning
        if warn { warning.show() } else { warning.hide() }
        if low { batteryWarning.show() } else { batteryWarning.hide() }
        if warn || low { notice.hide(fading: false) }
        // The time is up while the question about quitting waits for an answer: the answer is no longer needed.
        if timer.phase != .running, let question { question.window.sheetParent?.endSheet(question.window, returnCode: .cancel) }
        // A timer comes before an update.
        if timer.phase != .idle || low { closeUpdate() }
        updates.isHeld = !isIdle
    }

    private func timerEnded() {
        if battery.phase == .idle { lowBattery.warningEnded() }
        // The menu bar item and the plate go away first.
        DispatchQueue.main.async { [self] in
            refresh()
            powerChanged()
            offerUpdate(byHand: false)
        }
    }

    private func languageChanged() {
        NSApp.mainMenu = makeMenu()
        statusItem.redraw()
        settingsWindow?.title = navigation.tab.title
        WindowFactory.turn(mainWindow)
        WindowFactory.turn(settingsWindow)
        redraw()
    }

    /// The windows have no reason of their own to redraw their texts.
    private func redraw() {
        timer.objectWillChange.send()
        settings.objectWillChange.send()
    }

    private func makeMenu() -> NSMenu {
        MainMenu.make(target: self, about: #selector(showAbout), settings: #selector(openSettings), support: #selector(showSupport))
    }

    // MARK: Windows

    private var windows: [(window: NSWindow, kind: WindowPlaces.Kind)] {
        [(mainWindow, .main), (settingsWindow, .settings)].compactMap { window, kind in window.map { ($0, kind) } }
    }

    /// "quietly": macOS opens the app at login, and the user may be busy with something else already.
    private func showMainWindow(quietly: Bool = false) {
        if mainWindow == nil {
            mainNavigation.section = caffeine.isOn ? .caffeine : .sleep
            let window = WindowFactory.main(MainView(navigation: mainNavigation, timer: timer, battery: battery, caffeine: caffeine, lid: lid, settings: settings,
                                                     limits: limits, updates: updates) { [weak self] in self?.showSettings(nil) })
            window.delegate = self
            mainWindow = window
            // No field is being edited until the user chooses one.
            DispatchQueue.main.async { window.makeFirstResponder(nil) }
        }
        settings.isWindowOpen = true
        bringForward(mainWindow, .main, quietly: quietly)
        offerUpdate(byHand: false)
    }

    private func bringForward(_ window: NSWindow?, _ kind: WindowPlaces.Kind, quietly: Bool = false) {
        guard let window else { return }
        let isBack = enterDock()
        if !window.isVisible, !window.isMiniaturized { places.place(window, kind) }
        if DryRun.staysInBackground || quietly {
            window.orderFront(nil)
        } else {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            // An app that has just come back to the Dock gets its menus only with the second call.
            if isBack { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { NSApp.activate() } }
        }
    }

    /// Closes a window as the red button does. An update or a question in it waits for an answer and stays.
    private func putAway(_ window: NSWindow) {
        if let sheet = window.attachedSheet {
            guard sheet !== updateSheet, sheet !== question?.window else { return }
            window.endSheet(sheet)
            sheet.orderOut(nil)
        }
        if mayClose(window, closedBy: .app) { window.close() }
    }

    /// Whether the icon has just come back.
    private func enterDock() -> Bool {
        guard NSApp.activationPolicy() != .regular else { return false }
        notice.hide()
        NSApp.setActivationPolicy(.regular)
        DockIcon.show(settings.icon)
        return true
    }

    /// Nothing is open: the icon leaves the Dock, unless it has to stay there. The app goes on in the menu bar.
    private func leaveDock() {
        // The next window may be on its way already.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [self] in
            guard !panel.isShown, NSApp.activationPolicy() == .regular,
                  !DockIcon.isNeeded(hasWindow: !windows.isEmpty, showsInMenuBar: settings.showsInMenuBar, closing: settings.closing) else { return }
            NSApp.setActivationPolicy(.accessory)
            // macOS puts everything of the app away with the icon, but the plate before sleep must stay.
            for plate in warning.panels + batteryWarning.panels { plate.orderFrontRegardless() }
            sayWhereItIs()
        }
    }

    /// Only the first time, and never next to the warning before sleep.
    private func sayWhereItIs() {
        guard !settings.hasSaidWhereItIs, !warning.isShown, !batteryWarning.isShown else { return }
        settings.hasSaidWhereItIs = true
        notice.show(for: 12)
    }

    @objc private func openSettings() { showSettings(nil) }
    @objc private func showAbout() { showSettings(.about) }
    @objc private func showSupport() { showSettings(.support) }

    private func showSettings(_ tab: SettingsTab?) {
        if let tab { navigation.tab = tab }
        if settingsWindow == nil {
            let device = SettingsView.Device(hasBattery: power.reading != nil, hasBuiltInKeyboard: BluetoothPower.hasBuiltInKeyboard)
            let window = WindowFactory.settings(SettingsView(settings: settings, limits: limits, lid: lid, navigation: navigation, updates: updates, apps: InstalledApps(), device: device))
            window.delegate = self
            settingsWindow = window
        }
        bringForward(settingsWindow, .settings)
    }

    /// The red button and Command-W.
    func windowShouldClose(_ sender: NSWindow) -> Bool { mayClose(sender, closedBy: .user) }

    /// Quitting begins right here, while the window is still open: in a block of the main queue nothing could be given back.
    private func mayClose(_ window: NSWindow, closedBy closer: CloseAction.Closer) -> Bool {
        let kind = window === mainWindow ? WindowPlaces.Kind.main : .settings
        switch settings.closing.outcome(for: kind, hasTimer: timer.phase != .idle, closedBy: closer) {
        case .close:
            if kind == .main { settings.isWindowOpen = false }
            return true
        case .ask:
            askToQuit(closing: window)
        case .quit:
            settings.isWindowOpen = false
            NSApp.terminate(nil)
        }
        return false
    }

    /// A closed window goes away for good, with everything it has drawn. The next one is built anew.
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === mainWindow {
            mainWindow = nil
            if let settingsWindow { putAway(settingsWindow) }
        } else if window === settingsWindow { settingsWindow = nil } else { return }
        DispatchQueue.main.async { [self] in
            window.contentViewController = nil
            tidy()
        }
    }

    /// The settings go away together with the main window.
    func windowWillMiniaturize(_ notification: Notification) {
        if notification.object as? NSWindow === mainWindow, let settingsWindow { putAway(settingsWindow) }
    }

    /// Nothing is open: what was needed only for drawing goes back to macOS.
    private func tidy() {
        guard mainWindow == nil, settingsWindow == nil, !panel.isShown else { return }
        AppImages.forget()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { malloc_zone_pressure_relief(nil, 0) }
        leaveDock()
    }

    /// An open sheet must not hold up a restart of the Mac.
    func windowWillBeginSheet(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        DispatchQueue.main.async { window.attachedSheet?.preventsApplicationTerminationWhenModal = false }
    }

    /// A new version found meanwhile waited for this.
    func windowDidEndSheet(_ notification: Notification) {
        DispatchQueue.main.async { [self] in offerUpdate(byHand: false) }
    }

    func windowDidMove(_ notification: Notification) { remember(notification) }
    func windowDidResize(_ notification: Notification) { remember(notification) }

    private func remember(_ notification: Notification) {
        for (window, kind) in windows where window === notification.object as? NSWindow { places.remember(window, kind) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // At login macOS may ask twice: for the login item and for the last session.
        if !LoginItem.opened(by: NSAppleEventManager.shared().currentAppleEvent) { showMainWindow() }
        return false
    }

    /// The window came into view or left it: count by seconds or by minutes.
    func windowDidChangeOcclusionState(_ notification: Notification) {
        timer.tick()
        battery.tick()
    }

    // MARK: Updates

    /// Shows the new version in an open window. By itself only once for every version, and never while a timer runs.
    private func offerUpdate(byHand: Bool) {
        guard updates.found != nil, byHand || updates.isFresh, isIdle, updateSheet == nil, !mayQuit else { return }
        let open = windows.map(\.window).filter { $0.isVisible && !$0.isMiniaturized }
        // By itself it does not interrupt what the user reads in another sheet.
        guard byHand || open.allSatisfy({ $0.attachedSheet == nil }) else { return }
        let free = open.filter { $0.attachedSheet == nil }
        guard let parent = byHand ? free.last : free.first else { return }
        updates.prepareOffer()
        let later = { [weak self] in
            self?.updates.postpone()
            self?.closeUpdate()
        }
        let sheet = WindowFactory.sheet(Themed(settings: settings) { [updates, icon = settings.icon] in UpdateView(updates: updates, icon: icon, close: later) })
        updateSheet = sheet
        parent.beginSheet(sheet)
    }

    private func closeUpdate() {
        guard let sheet = updateSheet else { return }
        updates.cancelInstalling()
        updateSheet = nil
        sheet.sheetParent?.endSheet(sheet)
    }

    // MARK: Quitting

    /// Straight from the run loop: what is given back needs the main queue, and the caller may be holding it.
    private func quit() {
        mayQuit = true
        RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { NSApp.terminate(nil) } }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Logging out, restarting or shutting down: no questions.
        let sessionEnds = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: Self.quitReason) != nil
        if !sessionEnds, timer.phase != .idle, !mayQuit {
            askToQuit()
            return .terminateCancel
        }
        if sessionEnds { isNight = true }
        return finish(sender)
    }

    /// What is switched off comes back first.
    private func finish(_ sender: NSApplication) -> NSApplication.TerminateReply {
        caffeine.stop()
        lid.set(false)
        guard routine.isRunning || restorer.isWaiting || lid.isBusy else { return .terminateNow }
        routine.cancel()
        Task { @MainActor in
            await lid.settle()
            for _ in 0..<60 where routine.isRunning { try? await Task.sleep(nanoseconds: 100_000_000) }
            if restorer.isWaiting { await restorer.restoreNow() }
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    /// The question belongs to a window: the one that is being closed, or any open one. When none is open, the main one comes back for it.
    private func askToQuit(closing window: NSWindow? = nil) {
        guard question == nil else { return }
        let open = windows.map(\.window).filter { $0.isVisible && !$0.isMiniaturized }
        if open.isEmpty { showMainWindow() } else { NSApp.activate() }
        guard var parent = window ?? open.first(where: \.isKeyWindow) ?? open.first ?? mainWindow else { return }
        while let sheet = parent.attachedSheet { parent = sheet }
        let alert = NSAlert()
        alert.messageText = L("The timer is running. Quit and cancel it?")
        alert.addButton(withTitle: L("Quit"))
        alert.addButton(withTitle: L("Don't Quit")).keyEquivalent = "\u{1b}"
        question = alert
        alert.beginSheetModal(for: parent) { [self] answer in
            question = nil
            guard answer == .alertFirstButtonReturn else { return }
            if window != nil { settings.isWindowOpen = false }
            timer.cancel()
            quit()
        }
    }

    /// kAEQuitReason: present only when the whole session ends.
    private static let quitReason = AEKeyword(0x7768_793F) // 'why?'
}
