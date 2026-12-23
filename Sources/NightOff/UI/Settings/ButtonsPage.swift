// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The buttons with ready-made times of both sections. The main window changes at once.
struct ButtonsPage: View {
    let settings: Settings
    @UIState private var section: MainNavigation.Section

    init(settings: Settings, section: MainNavigation.Section = .sleep) {
        self.settings = settings
        _section = UIState(initialValue: section)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Segments(label: L("Mode"), choices: [(MainNavigation.Section.sleep, L("Sleep")), (.caffeine, L("Caffeine"))], selection: $section)
            SectionButtons(settings: settings, section: section).id(section)
        }
    }
}

private struct SectionButtons: View {
    let settings: Settings
    let section: MainNavigation.Section
    @UIState private var rows: [TimeList.Row]
    @Environment(\.palette) private var palette

    init(settings: Settings, section: MainNavigation.Section) {
        self.settings = settings
        self.section = section
        _rows = UIState(initialValue: TimeList.rows(section == .sleep ? settings.buttons : settings.caffeineButtons))
    }

    private var limit: Int { section == .sleep ? QuickButtons.limit : QuickButtons.caffeineLimit }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            TimeList(limit: limit, hasSeconds: section == .sleep, last: section == .caffeine ? L("No limit") : nil, save: save, rows: $rows)
            HStack {
                TimeList.addButton($rows, limit: limit)
                Spacer()
                Button(action: restoreStandard) { Text(verbatim: L("Restore defaults")).font(.system(size: 13, weight: .medium)) }
                    .buttonStyle(WordButtonStyle(tone: \.secondary))
            }
            Text(verbatim: section == .sleep ? L("Up to six buttons. Drag to change the order.") : L("Up to five buttons, and “No limit” always comes last."))
                .font(.system(size: 11.5))
                .foregroundStyle(palette.secondary.color)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 4)
        }
    }

    private func save(_ times: [Int]) { if section == .sleep { settings.setButtons(times) } else { settings.setCaffeineButtons(times) } }

    private func restoreStandard() {
        let standard = section == .sleep ? QuickButtons.standard : QuickButtons.standardCaffeine
        rows = TimeList.rows(standard)
        save(standard)
    }
}
