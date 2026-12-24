// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Combine
import Foundation

/// In the order of the themes they go with.
enum AppIcon: String, CaseIterable { case night, dawn, graphite, aurora, tale }

/// User settings, saved as soon as they change.
@MainActor
final class Settings: ObservableObject {
    static let warningChoices = [0, 30, 60, 120, 300]

    private let defaults: UserDefaults

    // MARK: General

    @Published var language: AppLanguage { didSet { defaults.set(language.rawValue, forKey: "language"); Loc.apply(language) } }
    @Published var icon: AppIcon { didSet { defaults.set(icon.rawValue, forKey: "icon") } }
    /// Seconds before the end; 0: no warning.
    @Published var warning: Int { didSet { defaults.set(warning, forKey: "warning") } }

    // MARK: Theme

    @Published var theme: Theme { didSet { defaults.set(theme.id, forKey: "theme") } }
    /// One theme for the light look of macOS and another for the dark one.
    @Published var followsSystem: Bool { didSet { defaults.set(followsSystem, forKey: "themeFollowsSystem") } }
    @Published var dayTheme: Theme { didSet { defaults.set(dayTheme.id, forKey: "dayTheme") } }
    @Published var nightTheme: Theme { didSet { defaults.set(nightTheme.id, forKey: "nightTheme") } }
    /// The look of macOS now.
    @Published var isSystemDark = false
    var shownTheme: Theme { !followsSystem ? theme : isSystemDark ? nightTheme : dayTheme }

    // MARK: Actions

    /// What is set in Settings.
    @Published private(set) var actions: ActionSet
    /// What is chosen in the main window now. It is not saved: the next launch begins with what is set in Settings.
    @Published private(set) var chosen: Set<NightAction>
    /// Which programs "Quit all apps" is about.
    @Published var quitRule: QuitRule { didSet { if quitRule != oldValue { defaults.set(quitRule.stored, forKey: "quitRule") } } }
    @Published var restoresAfterWake: Bool { didSet { defaults.set(restoresAfterWake, forKey: "restoreAfterWake") } }
    @Published var sleepsOnLowBattery: Bool { didSet { defaults.set(sleepsOnLowBattery, forKey: "lowBattery") } }
    @Published var lowBatteryLevel: Int { didSet { defaults.set(lowBatteryLevel, forKey: "lowBatteryLevel") } }
    /// The low charge has already put the Mac to sleep during this discharge.
    var lowBatteryHasWorked: Bool {
        get { defaults.bool(forKey: "lowBatteryHasWorked") }
        set { if newValue != lowBatteryHasWorked { defaults.set(newValue, forKey: "lowBatteryHasWorked") } }
    }

    // MARK: Time

    /// Always begins with the current time.
    @Published var clock = ClockChoice()
    /// "+15 min" and the others.
    @Published private(set) var buttons: [Int]

    // MARK: Caffeine

    /// The times to choose from; "No limit" comes after them.
    @Published private(set) var caffeineButtons: [Int]
    /// The last choice, in seconds; 0: no limit.
    @Published var caffeineTime: Int { didSet { defaults.set(caffeineTime, forKey: "caffeineTime") } }
    @Published var keepsDisplayOn: Bool { didSet { defaults.set(keepsDisplayOn, forKey: "caffeineDisplay") } }
    @Published var staysAwakeShut: Bool { didSet { defaults.set(staysAwakeShut, forKey: "caffeineLidClosed") } }

    // MARK: Menu bar

    @Published var showsInMenuBar: Bool { didSet { defaults.set(showsInMenuBar, forKey: "menuBar") } }
    @Published var menuBarSign: MenuBarSign { didSet { defaults.set(menuBarSign.rawValue, forKey: "menuBarSign") } }
    @Published var menuBarTime: MenuBarTime { didSet { defaults.set(menuBarTime.rawValue, forKey: "menuBarTime") } }
    /// The time left of Caffeine too, not only that of the timer.
    @Published var showsCaffeineTime: Bool { didSet { defaults.set(showsCaffeineTime, forKey: "menuBarCaffeineTime") } }
    @Published var panel: PanelLayout { didSet { defaults.set(panel.stored, forKey: "panel") } }
    var panelTheme: Theme { Theme.named(panel.theme) ?? shownTheme }
    /// "Custom time" of the panel in seconds; 0 while it is being typed.
    @Published var ownTime: Int { didSet { if ownTime > 0 { defaults.set(ownTime, forKey: "ownTime") } } }

    /// "At a set time" of the panel, in minutes from midnight.
    @Published var ownClock: Int { didSet { defaults.set(ownClock, forKey: "ownClock") } }

    // MARK: Windows

    @Published var closing: CloseAction { didSet { defaults.set(closing.rawValue, forKey: "closing") } }

    /// The main window was open when it was last heard of: a launch at login brings it back only then.
    var isWindowOpen: Bool {
        get { defaults.object(forKey: "windowIsOpen") as? Bool ?? true }
        set { if newValue != isWindowOpen { defaults.set(newValue, forKey: "windowIsOpen") } }
    }

    /// The first time the icon leaves the Dock, the app says where it has gone.
    var hasSaidWhereItIs: Bool {
        get { defaults.bool(forKey: "saidWhereItIs") }
        set { defaults.set(newValue, forKey: "saidWhereItIs") }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        Migration.run(defaults)
        let saved = Saved(defaults)
        language = saved.language
        icon = saved.icon
        warning = saved.warning
        theme = saved.theme
        followsSystem = saved.followsSystem
        dayTheme = saved.dayTheme
        nightTheme = saved.nightTheme
        actions = saved.actions
        chosen = saved.actions.on
        quitRule = saved.quitRule
        restoresAfterWake = saved.restoresAfterWake
        sleepsOnLowBattery = saved.sleepsOnLowBattery
        lowBatteryLevel = saved.lowBatteryLevel
        buttons = saved.buttons
        caffeineButtons = saved.caffeineButtons
        caffeineTime = saved.caffeineTime
        keepsDisplayOn = saved.keepsDisplayOn
        staysAwakeShut = saved.staysAwakeShut
        showsInMenuBar = saved.showsInMenuBar
        menuBarSign = saved.menuBarSign
        menuBarTime = saved.menuBarTime
        showsCaffeineTime = saved.showsCaffeineTime
        panel = saved.panel
        ownTime = saved.ownTime
        ownClock = saved.ownClock
        closing = saved.closing
        Loc.apply(language)
    }

    // MARK: Starting over

    /// What the user has chosen. The rest is not a choice: whether the window is open, what the low charge has already done.
    static let keys = ["language", "icon", "warning", "theme", "themeFollowsSystem", "dayTheme", "nightTheme", "actions", "quitRule", "restoreAfterWake",
                       "lowBattery", "lowBatteryLevel", "buttons", "caffeineButtons", "caffeineTime", "caffeineDisplay", "caffeineLidClosed", "menuBar", "menuBarSign",
                       "menuBarTime", "menuBarCaffeineTime", "panel", "ownTime", "ownClock", "closing", "saidWhereItIs"]

    /// Something that "Reset" would put back. Themes and icons are a matter of taste and do not count, nor do the times used last.
    var isChanged: Bool {
        let usual = Saved(nil)
        var menu = panel
        menu.theme = usual.panel.theme
        guard language == usual.language, warning == usual.warning, actions == usual.actions, quitRule == usual.quitRule,
              restoresAfterWake == usual.restoresAfterWake, sleepsOnLowBattery == usual.sleepsOnLowBattery, lowBatteryLevel == usual.lowBatteryLevel,
              buttons == usual.buttons, caffeineButtons == usual.caffeineButtons, keepsDisplayOn == usual.keepsDisplayOn, staysAwakeShut == usual.staysAwakeShut,
              showsInMenuBar == usual.showsInMenuBar, menuBarTime == usual.menuBarTime, showsCaffeineTime == usual.showsCaffeineTime,
              menu == usual.panel, closing == usual.closing else { return true }
        return false
    }

    /// Everything as on the first day, at once in all windows.
    func reset() {
        let usual = Saved(nil)
        language = usual.language
        icon = usual.icon
        warning = usual.warning
        theme = usual.theme
        followsSystem = usual.followsSystem
        dayTheme = usual.dayTheme
        nightTheme = usual.nightTheme
        actions = usual.actions
        chosen = usual.actions.on
        quitRule = usual.quitRule
        restoresAfterWake = usual.restoresAfterWake
        sleepsOnLowBattery = usual.sleepsOnLowBattery
        lowBatteryLevel = usual.lowBatteryLevel
        clock = ClockChoice()
        buttons = usual.buttons
        caffeineButtons = usual.caffeineButtons
        caffeineTime = usual.caffeineTime
        keepsDisplayOn = usual.keepsDisplayOn
        staysAwakeShut = usual.staysAwakeShut
        showsInMenuBar = usual.showsInMenuBar
        menuBarSign = usual.menuBarSign
        menuBarTime = usual.menuBarTime
        showsCaffeineTime = usual.showsCaffeineTime
        panel = usual.panel
        ownTime = usual.ownTime
        ownClock = usual.ownClock
        closing = usual.closing
        Self.keys.forEach(defaults.removeObject)
    }

    // MARK: Changing the actions

    /// What will be done, in the order of the buttons. A removed action is never among it.
    var selection: [NightAction] { actions.order.filter(chosen.contains) }

    /// The low charge: the same, and sleep in any case.
    var lowBatterySelection: [NightAction] { selection.contains(.sleep) ? selection : selection + [.sleep] }

    /// A press in the main window: for this time only.
    func choose(_ action: NightAction, _ isOn: Bool) {
        if isOn { chosen.insert(action) } else { chosen.remove(action) }
    }

    /// The timer that has survived a crash brings its own actions along.
    func choose(_ actions: [NightAction]) { chosen = Set(actions) }

    /// The timer has gone off: back to what is set in Settings.
    func forgetChoice() { if chosen != actions.on { chosen = actions.on } }

    /// The switch in Settings. The main window follows at once.
    func setDefault(_ action: NightAction, _ isOn: Bool) {
        change { $0.set(action, isOn) }
        choose(action, isOn)
    }

    func remove(_ action: NightAction) { change { $0.remove(action) } }

    func putBack(_ action: NightAction) {
        change { $0.putBack(action) }
        choose(action, actions.on.contains(action))
    }

    func moveAction(from: Int, to: Int) { change { $0.move(from: from, to: to) } }

    func restoreStandardActions() {
        change { $0 = .standard }
        chosen = ActionSet.standard.on
    }

    private func change(_ body: (inout ActionSet) -> Void) {
        var set = actions
        body(&set)
        guard set != actions else { return }
        actions = set
        defaults.set(set.stored, forKey: "actions")
    }

    /// "Quit all apps" says what it is really going to do.
    func title(_ action: NightAction) -> String {
        guard action == .quitApps else { return action.title }
        if quitRule.mode == .only { return L("Quit chosen apps") }
        return quitRule.chosen.isEmpty ? action.title : L("Quit all apps except the chosen ones")
    }

    /// There is something to wait for: a Mac that can neither sleep nor lock never "wakes up".
    var canRestoreAfterWake: Bool { !Set(actions.order).isDisjoint(with: [.sleep, .lock]) }

    // MARK: Changing the buttons

    func setButtons(_ list: [Int]) {
        let clean = QuickButtons.clean(list, limit: QuickButtons.limit)
        guard clean != buttons else { return }
        buttons = clean
        defaults.set(clean, forKey: "buttons")
    }

    func setCaffeineButtons(_ list: [Int]) {
        let clean = QuickButtons.clean(list, limit: QuickButtons.caffeineLimit)
        guard clean != caffeineButtons else { return }
        caffeineButtons = clean
        defaults.set(clean, forKey: "caffeineButtons")
        let offered = Self.offered(caffeineTime, among: clean)
        if offered != caffeineTime { caffeineTime = offered }
    }

    /// The choice has to be one of the buttons: otherwise nobody could see what is chosen.
    fileprivate static func offered(_ time: Int, among buttons: [Int]) -> Int {
        time == 0 || buttons.contains(time) ? time : buttons.first ?? 0
    }

    // MARK: Reading

    /// The chosen moment; nil when there is nothing to start.
    func target(now: Date, calendar: Calendar = .current) -> Date? {
        guard !clock.isLive else { return nil }
        let result = clock.result(now: now, calendar: calendar)
        return result.hasPassed ? nil : result.date
    }
}

/// What is saved, and the usual value of everything that is not. Nil: a Mac that has never seen Night Off.
@MainActor
private struct Saved {
    let language: AppLanguage, icon: AppIcon, warning: Int
    let theme: Theme, followsSystem: Bool, dayTheme: Theme, nightTheme: Theme
    let actions: ActionSet, quitRule: QuitRule, restoresAfterWake: Bool
    let sleepsOnLowBattery: Bool, lowBatteryLevel: Int
    let buttons: [Int], caffeineButtons: [Int], caffeineTime: Int
    let keepsDisplayOn: Bool, staysAwakeShut: Bool
    let showsInMenuBar: Bool, menuBarSign: MenuBarSign, menuBarTime: MenuBarTime, showsCaffeineTime: Bool
    let panel: PanelLayout, ownTime: Int, ownClock: Int
    let closing: CloseAction

    init(_ defaults: UserDefaults?) {
        func value<Value>(_ key: String, _ usual: Value) -> Value { defaults?.object(forKey: key) as? Value ?? usual }
        func word(_ key: String) -> String? { defaults?.string(forKey: key) }

        language = word("language").flatMap(AppLanguage.init) ?? .system
        icon = word("icon").flatMap(AppIcon.init) ?? .night
        let seconds = value("warning", 60)
        warning = Settings.warningChoices.contains(seconds) ? seconds : 60
        theme = Theme.named(word("theme")) ?? .nightOff
        followsSystem = value("themeFollowsSystem", false)
        dayTheme = Theme.named(word("dayTheme")) ?? .light
        nightTheme = Theme.named(word("nightTheme")) ?? .dark
        actions = ActionSet(stored: defaults?.object(forKey: "actions")) ?? .standard
        quitRule = QuitRule(stored: defaults?.object(forKey: "quitRule"))
        restoresAfterWake = value("restoreAfterWake", true)
        sleepsOnLowBattery = value("lowBattery", false)
        lowBatteryLevel = min(max(value("lowBatteryLevel", 20), LowBatteryGuard.levels.lowerBound), LowBatteryGuard.levels.upperBound)
        buttons = QuickButtons.clean(value("buttons", QuickButtons.standard), limit: QuickButtons.limit)
        caffeineButtons = QuickButtons.clean(value("caffeineButtons", QuickButtons.standardCaffeine), limit: QuickButtons.caffeineLimit)
        caffeineTime = Settings.offered(value("caffeineTime", 3600), among: caffeineButtons)
        keepsDisplayOn = value("caffeineDisplay", true)
        staysAwakeShut = value("caffeineLidClosed", false)
        showsInMenuBar = value("menuBar", true)
        menuBarSign = word("menuBarSign").flatMap(MenuBarSign.init) ?? .logo
        menuBarTime = word("menuBarTime").flatMap(MenuBarTime.init) ?? .words
        showsCaffeineTime = value("menuBarCaffeineTime", true)
        panel = PanelLayout(stored: defaults?.object(forKey: "panel"))
        ownTime = Schedule.clamp(seconds: value("ownTime", 2700))
        ownClock = min(max(value("ownClock", 23 * 60), 0), 24 * 60 - 1)
        closing = word("closing").flatMap(CloseAction.init) ?? .dock
    }
}
