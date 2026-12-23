// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// Which section of the main window is open.
@MainActor
final class MainNavigation: ObservableObject {
    enum Section { case sleep, caffeine }
    @Published var section: Section
    /// What a closed lid means and which permission it needs.
    @Published var explainsLid = false
    init(_ section: Section = .sleep) { self.section = section }
}

/// The main window: when to fall asleep, and Caffeine.
struct MainView: View {
    @ObservedObject var navigation: MainNavigation
    let timer: SleepTimer
    /// The last minute before sleep on a low charge.
    let battery: SleepTimer
    let caffeine: Caffeine
    let lid: ClosedLid
    let settings: Settings
    let limits: ActionLimits
    @ObservedObject var updates: UpdateController
    var hasLid = SystemSleep.hasLid
    let openSettings: () -> Void

    /// The same in every state and in every language.
    static let size = CGSize(width: 384, height: 682)
    private static let header: CGFloat = 52

    var body: some View {
        Themed(settings: settings) {
            GeometryReader { area in
                if area.size.height < Self.size.height - Self.header {
                    // The screen is too low for the whole window.
                    ScrollView(.vertical) { page }
                } else {
                    page
                }
            }
            .modifier(WindowHeader(height: Self.header) {
                HStack {
                    AppTitle(settings: settings, side: 22)
                    Spacer()
                    gear
                }
                // Next to the buttons of the window, and in line with the cards on the other side.
                .padding(.leading, 98)
                .padding(.trailing, 18)
            })
            .sheet(isPresented: $navigation.explainsLid) {
                Themed(settings: settings) { LidSheet(settings: settings, lid: lid) { navigation.explainsLid = false } }
            }
        }
    }

    private var page: some View {
        MainPage(navigation: navigation, timer: timer, battery: battery, caffeine: caffeine, lid: lid, settings: settings, limits: limits, hasLid: hasLid)
            .frame(width: Self.size.width, height: Self.size.height - Self.header, alignment: .top)
    }

    private var gear: some View {
        Button(action: openSettings) {
            Image(systemName: "gearshape").font(.system(size: 14.5, weight: .medium))
        }
        .buttonStyle(RoundButtonStyle(size: 32))
        .overlay(alignment: .topTrailing) {
            if updates.found != nil { NewsDot().offset(x: 1, y: -1) }
        }
        .help(note)
        .accessibilityLabel(Text(verbatim: note))
    }

    private var note: String {
        guard let version = updates.found?.version.text else { return L("Settings") }
        return L("Settings") + ". " + L("Version %@ is available", version)
    }
}

/// The icon and the name in a header.
struct AppTitle: View {
    @ObservedObject var settings: Settings
    let side: CGFloat

    var body: some View {
        HStack(spacing: 10) {
            AppIconView(icon: settings.icon, side: side)
            Text(verbatim: "Night Off").font(.system(size: 14, weight: .semibold))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A new version is waiting.
struct NewsDot: View {
    @Environment(\.palette) private var palette
    var body: some View { Circle().fill(palette.accent.color).frame(width: 8, height: 8).accessibilityHidden(true) }
}

/// What is under the header. The checks of the layout measure it.
struct MainPage: View {
    @ObservedObject var navigation: MainNavigation
    @ObservedObject var timer: SleepTimer
    @ObservedObject var battery: SleepTimer
    let caffeine: Caffeine
    let lid: ClosedLid
    let settings: Settings
    let limits: ActionLimits
    var hasLid = true

    var body: some View {
        VStack(spacing: 12) {
            // A low charge comes before everything else.
            if battery.phase != .idle {
                CountdownView(timer: battery, settings: settings, limits: limits)
            } else {
                Segments(label: L("Mode"), choices: [(MainNavigation.Section.sleep, L("Sleep")), (.caffeine, L("Caffeine"))], selection: $navigation.section)
                switch navigation.section {
                case .caffeine:
                    CaffeinePage(caffeine: caffeine, lid: lid, settings: settings, hasLid: hasLid, hasTimer: timer.phase != .idle) { navigation.explainsLid = true }
                case .sleep:
                    if timer.phase != .idle {
                        CountdownView(timer: timer, settings: settings, limits: limits)
                    } else {
                        SleepPage(timer: timer, caffeine: caffeine, settings: settings, limits: limits)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 2)
        .padding(.bottom, 18)
    }
}

/// The header of a window: what stands in its title bar next to the red, yellow and green buttons, and the background
/// under all of it. It is a part of the content, so that it turns round at once with a language written from right to left.
struct WindowHeader<Header: View>: ViewModifier {
    let height: CGFloat
    @ViewBuilder let header: () -> Header

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            header()
                .frame(maxWidth: .infinity)
                .frame(height: height)
            content
        }
        .background(ThemeBackground())
    }
}
