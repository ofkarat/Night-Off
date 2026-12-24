// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

@MainActor func windowTests() async {
    typealias Display = WindowPlace.Display
    /// A display with a menu bar and a Dock.
    func display(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, bottom: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0) -> Display {
        Display(frame: CGRect(x: x, y: y, width: width, height: height),
                visible: CGRect(x: x + left, y: y + bottom, width: width - left - right, height: height - bottom - 38))
    }
    let size = MainView.size
    let laptop = display(0, 0, 1512, 982, bottom: 80)
    let large = display(1512, -200, 2560, 1440)

    await test("the first time: in the middle between the menu bar and the Dock") {
        for one in [laptop, display(0, 0, 1512, 982, left: 90), display(0, 0, 1512, 982, right: 90), display(0, 0, 1280, 800, bottom: 70)] {
            let frame = WindowPlace.frame(saved: nil, size: size, displays: [one, large], main: one)
            equal(frame.size, size)
            expect(one.visible.contains(frame))
            expect(abs(frame.midX - one.visible.midX) <= 1 && abs(frame.midY - one.visible.midY) <= 1)
        }
    }
    await test("later: where the user left it, on the second display too") {
        for place in [CGPoint(x: 40, y: 120), CGPoint(x: 1000, y: 262), CGPoint(x: 1600, y: -150), CGPoint(x: 3500, y: 400)] {
            let saved = CGRect(origin: place, size: size)
            equal(WindowPlace.frame(saved: saved, size: size, displays: [laptop, large], main: laptop), saved)
        }
        // Above and to the left of the main display.
        let above = display(-1920, 982, 1920, 1080), saved = CGRect(origin: CGPoint(x: -900, y: 1100), size: size)
        equal(WindowPlace.frame(saved: saved, size: size, displays: [laptop, above], main: laptop), saved)
    }
    await test("the second display is gone: as a whole on the one that is left") {
        for place in [CGPoint(x: 1600, y: -150), CGPoint(x: 3500, y: 400), CGPoint(x: 1400, y: 900)] {
            let frame = WindowPlace.frame(saved: CGRect(origin: place, size: size), size: size, displays: [laptop], main: laptop)
            equal(frame.size, size)
            expect(laptop.visible.contains(frame), "\(place): \(frame)")
        }
    }
    await test("the Dock has grown or moved, the resolution is lower: the window moves inside") {
        let low = CGRect(x: 0, y: 0, width: size.width, height: size.height), right = CGRect(x: 1128, y: 200, width: size.width, height: size.height)
        for one in [laptop, display(0, 0, 1512, 982, bottom: 140), display(0, 0, 1512, 982, left: 100), display(0, 0, 1512, 982, right: 100), display(0, 0, 1147, 745)] {
            for saved in [low, right] {
                let frame = WindowPlace.frame(saved: saved, size: size, displays: [one], main: one)
                equal(frame.size, size)
                expect(one.visible.contains(frame), "\(one.visible): \(frame)")
            }
        }
    }
    await test("a display lower than the window: the window is as high as the display") {
        let small = display(0, 0, 1024, 640, bottom: 60)
        for saved in [nil, CGRect(x: 900, y: 10, width: size.width, height: size.height)] {
            let frame = WindowPlace.frame(saved: saved, size: size, displays: [small], main: small)
            equal(frame.height, small.visible.height)
            expect(small.visible.contains(frame))
        }
    }

    let name = "com.ab.nightoff.tests.windows.\(getpid())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    let settings = Settings(defaults: defaults), open = ActionLimits(problems: [:])
    let updates = UpdateController(defaults: defaults, source: UpdateSource(), installer: nil)
    let battery = SleepTimer(kind: .battery, store: nil, ticksByItself: false), timer = SleepTimer(store: nil, ticksByItself: false)
    let caffeine = Caffeine(settings: settings, lock: TrialWakeLock(), endsByItself: false), lid = ClosedLid(control: TrialLid(), note: testRoot.appendingPathComponent("window-note"))
    let navigation = MainNavigation()
    @MainActor func mainView() -> MainView {
        MainView(navigation: navigation, timer: timer, battery: battery, caffeine: caffeine, lid: lid, settings: settings, limits: open, updates: updates, hasLid: true) {}
    }
    /// On the display, but not to be seen.
    @MainActor func show(_ window: NSWindow) {
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
    }

    await test("both windows are remembered with their place, the settings with their size") {
        guard let room = NSScreen.main?.visibleFrame, room.width >= 900, room.height >= MainView.size.height else { return }
        let places = WindowPlaces(defaults: defaults)
        let main = WindowFactory.main(mainView())
        places.place(main, .main)
        equal(main.frame.size, MainView.size)
        expect(room.contains(main.frame) && abs(main.frame.midX - room.midX) <= 1 && abs(main.frame.midY - room.midY) <= 1, "the first time")
        show(main)
        main.setFrameOrigin(CGPoint(x: room.minX + 31, y: room.minY + 7))
        places.remember(main, .main)
        main.orderOut(nil)
        main.setFrameOrigin(CGPoint(x: room.minX + 200, y: room.minY))
        places.remember(main, .main)
        places.place(main, .main)
        equal(main.frame, CGRect(origin: CGPoint(x: room.minX + 31, y: room.minY + 7), size: MainView.size), "closed and opened")

        let window = WindowFactory.settings(SettingsView(settings: settings, limits: open, lid: lid, navigation: SettingsNavigation(), updates: updates))
        places.place(window, .settings)
        equal(window.frame.size, SettingsView.size)
        equal(window.minSize, SettingsView.smallest)
        expect(window.styleMask.contains(.resizable) && !main.styleMask.contains(.resizable))
        show(window)
        let changed = CGRect(x: room.minX + 12, y: room.minY + 20, width: 760, height: 540)
        window.setFrame(changed, display: true)
        places.remember(window, .settings)
        window.orderOut(nil)
        let again = WindowFactory.settings(SettingsView(settings: settings, limits: open, lid: lid, navigation: SettingsNavigation(), updates: updates))
        WindowPlaces(defaults: defaults).place(again, .settings)
        equal(again.frame, changed, "the next launch")
    }
    await test("the settings on the screen cannot be squeezed") {
        let window = WindowFactory.settings(SettingsView(settings: settings, limits: open, lid: lid, navigation: SettingsNavigation(), updates: updates))
        show(window)
        defer { window.orderOut(nil) }
        // SwiftUI sets the smallest size to zero a moment after the window has appeared.
        try await Task.sleep(nanoseconds: 300_000_000)
        for size in [CGSize(width: 300, height: 200), CGSize(width: 800, height: 200), CGSize(width: 300, height: 600)] {
            window.setFrame(CGRect(origin: window.frame.origin, size: size), display: true)
            // The window corrects itself with the next layout.
            try await Task.sleep(nanoseconds: 100_000_000)
            equal(window.frame.size, CGSize(width: max(size.width, SettingsView.smallest.width), height: max(size.height, SettingsView.smallest.height)))
        }
    }
    await test("Enter starts the chosen time, and nothing without one") {
        let window = WindowFactory.main(mainView())
        show(window)
        defer {
            window.orderOut(nil)
            timer.cancel()
            settings.clock = ClockChoice()
        }
        @MainActor func enter() async {
            window.contentView?.layoutSubtreeIfNeeded()
            await Task.yield()
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                         characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)
            if let event { window.sendEvent(event) }
        }
        await enter()
        equal(timer.phase, .idle)
        settings.clock.add(1800, now: Date(), calendar: .current)
        await enter()
        equal(timer.phase, .running)
        expect(abs((timer.active?.end.timeIntervalSinceNow ?? 0) - 1800) < 5)
    }
    await test("the main window has one size on every page, with any number of buttons") {
        let window = WindowFactory.main(mainView())
        let frame = window.frame
        equal(frame.size, MainView.size)
        @MainActor func look(_ what: String) async {
            window.contentView?.layoutSubtreeIfNeeded()
            await Task.yield()
            equal(window.frame, frame, what)
        }
        for count in 0...6 {
            settings.setButtons(Array(QuickButtons.standard.prefix(count)))
            await look("\(count) buttons")
        }
        settings.clock.add(900, now: Date(), calendar: .current)
        await look("a chosen time")
        timer.start(end: Date().addingTimeInterval(600), isExact: false)
        await look("the countdown")
        navigation.section = .caffeine
        await look("Caffeine")
        caffeine.start(seconds: 600)
        await look("Caffeine is on")
        caffeine.stop()
        timer.cancel()
        navigation.section = .sleep
        await look("back")
    }
    await test("everything fits into the main window in all 40 languages") {
        defer { settings.language = .system }
        let room = MainView.size.height - 52
        @MainActor func check(_ timer: SleepTimer, _ battery: SleepTimer, _ what: String, section: MainNavigation.Section = .sleep) {
            let page = MainPage(navigation: MainNavigation(section), timer: timer, battery: battery, caffeine: caffeine, lid: lid, settings: settings, limits: open)
            let height = NSHostingView(rootView: Themed(settings: settings) { page.frame(width: MainView.size.width) }).fittingSize.height
            expect(height <= room, "\(settings.language.rawValue), \(what): \(height) of \(room)")
        }
        let running = SleepTimer(store: nil, ticksByItself: false), low = SleepTimer(kind: .battery, store: nil, ticksByItself: false)
        running.start(end: Date().addingTimeInterval(40_000), isExact: false)
        low.start(end: Date().addingTimeInterval(60), isExact: false)
        settings.setButtons([5415, 9015, 12_615, 16_215, 19_815, 82_859])
        settings.setCaffeineButtons([5415, 9015, 12_615, 16_215, 19_815])
        for language in AppLanguage.all {
            settings.language = language
            for action in NightAction.allCases { settings.choose(action, true) }
            check(timer, battery, "Sleep")
            check(running, battery, "the countdown")
            check(timer, low, "the low charge")
            check(timer, battery, "Caffeine", section: .caffeine)
            caffeine.start(seconds: 82_859)
            check(timer, battery, "Caffeine is on", section: .caffeine)
            caffeine.stop()
        }
    }
    await test("no short text is cut off in any of the 40 languages") {
        defer { settings.language = .system }
        func width(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight) -> CGFloat {
            (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width
        }
        for language in AppLanguage.all {
            settings.language = language
            /// "least": how much smaller the text may get in its place.
            func fits(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight, in room: CGFloat, least: CGFloat) {
                let wide = width(text, size, weight) * least
                expect(wide <= room, "\(language.rawValue): \(text): \(Int(wide)) of \(Int(room))")
            }
            let left = Fmt.duration(82_800 + 59 * 60), time = Fmt.time(Date(timeIntervalSinceReferenceDate: 12 * 3600), seconds: false), day = Fmt.day(Date(), short: true)
            for text in [L("Sleep"), L("Caffeine")] { fits(text, 13, .semibold, in: 158, least: 0.75) }
            for text in [L("Quick"), L("Standard"), L("Full")] { fits(text, 13, .semibold, in: 92, least: 0.75) }
            for text in [L("All except chosen"), L("Only chosen")] { fits(text, 13, .semibold, in: 230, least: 0.75) }
            fits(L("Fall asleep now"), 13.5, .semibold, in: 240, least: 0.7)
            fits(L("No limit"), 13, .medium, in: 80, least: 0.7)
            fits(L("Fall asleep"), 13.5, .semibold, in: 88, least: 0.7)
            for text in [L("Start"), L("Start instead of Caffeine"), L("Start Caffeine"), L("Enough caffeine"), L("Turn on instead of the timer")] { fits(text, 15.5, .semibold, in: 316, least: 0.75) }
            for text in [L("The Mac will fall asleep today at %1$@, in %2$@", time, left), L("The Mac will fall asleep tomorrow at %1$@, in %2$@", time, left),
                         L("The Mac will fall asleep on %1$@ at %2$@, in %3$@", day, time, left), L("%1$@ left, until %2$@", left, time), L("Press the cup and it will change its mind")] {
                fits(text, 14.5, .semibold, in: 348, least: 0.65)
            }
            fits(ActionLine.text(NightAction.standardOrder), 12.5, .regular, in: 288, least: 0.65)
            for text in [L("The Mac is awake"), L("The Mac may fall asleep")] { fits(text, 20, .bold, in: 348, least: 0.7) }
            for text in [L("The Mac is awake, %@ left", left), L("The Mac may fall asleep"), L("Until you say when"), L("Turn on instead of the timer")] { fits(text, 12, .regular, in: 196, least: 0.75) }
            for tab in SettingsTab.allCases { fits(tab.title, 13, .medium, in: 136, least: 0.75) }
            // Two lines at most: the rows of the switches of Caffeine have one height.
            for text in [L("Keep the display on too"), L("Stay awake with the lid closed")] { fits(text, 13, .medium, in: 2 * 225, least: 1) }
        }
    }
    await test("only a copy in the folder with programs opens at login") {
        let home = URL(fileURLWithPath: "/Users/someone")
        func isAtHome(_ path: String) -> Bool { LoginItem.isAtHome(URL(fileURLWithPath: path), home: home) }
        for path in ["/Applications/Night Off.app", "/Applications/Tools/Night Off.app", "/Users/someone/Applications/Night Off.app"] { expect(isAtHome(path), path) }
        for path in ["/Volumes/Night Off/Night Off.app", "/Users/someone/Downloads/Night Off.app", "/private/var/folders/x/AppTranslocation/y/Night Off.app"] { expect(!isAtHome(path), path) }
    }
    await test("opened by macOS at login or by the user") {
        func event(_ id: AEEventID, _ property: OSType? = nil) -> NSAppleEventDescriptor {
            let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: id, targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
            if let property { event.setParam(NSAppleEventDescriptor(enumCode: property), forKeyword: AEKeyword(keyAEPropData)) }
            return event
        }
        expect(LoginItem.opened(by: event(AEEventID(kAEOpenApplication), OSType(keyAELaunchedAsLogInItem))))
        expect(!LoginItem.opened(by: event(AEEventID(kAEOpenApplication))))
        expect(!LoginItem.opened(by: event(AEEventID(kAEReopenApplication))))
        expect(!LoginItem.opened(by: event(AEEventID(kAEOpenDocuments), OSType(keyAELaunchedAsLogInItem))))
        expect(!LoginItem.opened(by: nil))
    }
    await test("whether the window was open is remembered for the next login") {
        expect(Settings(defaults: defaults).isWindowOpen, "never opened before")
        settings.isWindowOpen = false
        expect(!Settings(defaults: defaults).isWindowOpen)
        settings.isWindowOpen = true
        expect(Settings(defaults: defaults).isWindowOpen)
    }
}
