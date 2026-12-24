// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

struct AboutPage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var updates: UpdateController
    @UIState private var showsLicense = false
    @UIState private var showsNews = false
    /// The way back, as long as the page is open.
    @UIState private var reset: FactoryReset?
    @Environment(\.palette) private var palette

    static let developer = "Karat"
    static let version = Version.current.text

    var body: some View {
        VStack(spacing: 13) {
            HStack(spacing: 24) {
                AppIconView(icon: settings.icon, side: 76).shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "Night Off").font(.system(size: 22, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Text(verbatim: L("Version %@", Self.version)).font(.system(size: 13)).foregroundStyle(palette.secondary.color)
                    Text(verbatim: L("Developer: %@", Self.developer)).font(.system(size: 13, weight: .semibold)).padding(.top, 3)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            card { updateRows }
            card { otherRows }
            Card(padding: 0, isRed: true) { resetRow.padding(.horizontal, 14) }
            Text(verbatim: L("© 2026 Karat. All rights reserved.")).font(.system(size: 12)).foregroundStyle(palette.secondary.color)
        }
        .frame(maxWidth: .infinity)
        .onAppear { updates.forgetMessage() }
        .sheet(isPresented: $showsLicense) {
            Themed(settings: settings) { LicenseView { showsLicense = false } }
        }
        .sheet(isPresented: $showsNews) {
            Themed(settings: settings) { WhatsNewView { showsNews = false } }
        }
    }

    private func card<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        let rows = rows()
        return Card(padding: 0) { VStack(spacing: 0) { rows }.padding(.horizontal, 14) }
    }

    @ViewBuilder private var updateRows: some View {
        if let new = updates.found {
            SettingsRow(title: L("Version %@ is available", new.version.text), note: L("You have version %@", Self.version), sign: { symbol("arrow.down.circle") }) {
                RowButton(L("Update")) { updates.showOffer() }.disabled(updates.isHeld)
            }
            Divide()
        }
        SettingsRow(title: L("Updates"), note: note, sign: { symbol("arrow.triangle.2.circlepath") }) {
            RowButton(L("Check")) { Task { await updates.look(byHand: true) } }.disabled(updates.check == .running)
        }
        Divide()
        SettingsRow(title: L("Check automatically"), note: L("Once a day, through GitHub"), sign: { symbol("clock") }) {
            Toggle(isOn: $updates.isAutomatic) { Text(verbatim: L("Check automatically")) }.toggleStyle(ThemeToggleStyle())
        }
        Divide()
        SettingsRow(title: L("What's New"), sign: { symbol("sparkles") }) { RowButton(L("Show")) { showsNews = true } }
    }

    @ViewBuilder private var otherRows: some View {
        SettingsRow(title: L("Star on GitHub"), note: L("A star is free and makes my day"), sign: { symbol("star") }) {
            RowButton(L("Open")) { updates.openPage(updates.source.page) }
        }
        Divide()
        SettingsRow(title: L("License"), sign: { symbol("scroll") }) { RowButton(L("Show")) { showsLicense = true } }
        Divide()
        SettingsRow(title: L("Log"), note: L("In case something went wrong"), sign: { symbol("doc.text") }) {
            RowButton(L("Show")) { NSWorkspace.shared.open(EventLog.shared.prepareFile()) }
        }
    }

    private var resetRow: some View {
        SettingsRow(title: L("Reset everything to factory settings"), note: reset == nil ? nil : L("Everything is as on the first day"),
                    sign: { SignTile(isRed: true) { Image(systemName: "arrow.counterclockwise").font(.system(size: 14, weight: .medium)) } }) {
            if let reset {
                RowButton(L("Undo")) {
                    reset.undo()
                    self.reset = nil
                }
            } else {
                RowButton(L("Reset"), isRed: true) { reset = FactoryReset(settings, updates) }
            }
        }
    }

    /// Nil until something is known.
    private var note: String? {
        switch updates.check {
        case .idle: return updates.isKnownLatest ? L("You have the latest version") : nil
        case .running: return L("Checking…")
        case .upToDate: return L("You have the latest version")
        case .noAnswer: return L("Could not check. Try again later")
        }
    }

    private func symbol(_ name: String) -> some View {
        SignTile { Image(systemName: name).font(.system(size: 14, weight: .medium)) }
    }
}

/// The versions from the newest to the first.
struct WhatsNewView: View {
    let close: () -> Void
    @UIState private var versions: [VersionNews] = []
    @Environment(\.palette) private var palette

    var body: some View {
        SheetFace(width: 440) {
            Text(verbatim: L("What's New")).font(.system(size: 17, weight: .bold)).accessibilityAddTraits(.isHeader)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(versions) { news in
                        VStack(alignment: .leading, spacing: 7) {
                            Text(verbatim: L("Version %@", news.version)).font(.system(size: 15, weight: .semibold)).foregroundStyle(palette.accent.color).accessibilityAddTraits(.isHeader)
                            if let story = news.story {
                                Group {
                                    Text(verbatim: story.intro).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                                    ForEach(story.points, id: \.title) { Point(title: $0.title, $0.text) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .direction(of: story.intro)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 10)
            }
            .frame(height: 340)
            .padding(.top, 16)
            .onAppear { versions = VersionNews.load() }
            HStack {
                Spacer()
                Button(action: close) { Text(verbatim: L("Done")) }
                    .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 14)
        }
    }
}

/// In short in the language of the interface, and the full text of LICENSE.md.
struct LicenseView: View {
    let close: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        SheetFace(width: 440) {
            Text(verbatim: L("License")).font(.system(size: 17, weight: .bold)).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                Point(L("You may use the official builds of Night Off for free on any Mac, including at work."))
                Point(L("You may not change, distribute or sell the app."))
                Point(L("The Night Off name, logo and icons belong to Karat."))
            }
            .padding(.top, 12)
            ScrollView(.vertical) {
                Text(verbatim: Self.text)
                    .font(.system(size: 11.5))
                    .textSelection(.enabled)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .frame(height: 230)
            .background(palette.field.color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            // The text of the license is English in every language.
            .environment(\.layoutDirection, .leftToRight)
            .padding(.top, 14)
            HStack {
                Spacer()
                Button(action: close) { Text(verbatim: L("Done")) }
                    .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 14)
        }
    }

    static let text: String = Loc.resources.url(forResource: "LICENSE", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
}
