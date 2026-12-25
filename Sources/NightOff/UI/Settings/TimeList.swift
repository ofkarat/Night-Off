// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A list of times that can be changed, moved, added and deleted: the buttons of a section or of the panel.
struct TimeList: View {
    struct Row: Identifiable, Equatable {
        let id = UUID()
        var seconds: Int
        /// "No limit" of Caffeine: it can be moved, but not changed or deleted.
        var hasNoLimit = false
        var isNew = false

        var title: String { hasNoLimit ? L("No limit") : Fmt.exact(seconds) }
    }

    /// The last ones cannot be deleted.
    var least = 0
    var hasSeconds = false
    let save: ([Int]) -> Void
    /// What is on the page: a new or half-typed row is here but not in the settings yet.
    @Binding var rows: [Row]
    @Environment(\.palette) private var palette

    /// A zero among them is "No limit".
    static func rows(_ times: [Int]) -> [Row] { times.map { Row(seconds: $0, hasNoLimit: $0 == 0) } }

    var body: some View {
        if !rows.isEmpty {
            Card(padding: 0) {
                ReorderRows(ids: rows.map(\.id), name: { id in rows.first { $0.id == id }?.title ?? "" }, move: { from, to in
                    var new = rows
                    new.insert(new.remove(at: from), at: to)
                    change(new)
                }) { id in
                    if let row = rows.first(where: { $0.id == id }) { line(row) }
                }
            }
        }
    }

    /// Where a new row comes: as long as "No limit" is the last one, it stays the last one.
    static func place(in rows: [Row]) -> Int { rows.last?.hasNoLimit == true ? rows.count - 1 : rows.count }

    /// "Add" under the list.
    static func addButton(_ rows: Binding<[Row]>, limit: Int) -> some View {
        Button { rows.wrappedValue.insert(Row(seconds: 0, isNew: true), at: place(in: rows.wrappedValue)) } label: {
            HStack(spacing: 7) {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold))
                Text(verbatim: L("Add"))
            }
        }
        .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
        .disabled(rows.wrappedValue.count >= limit)
    }

    private func line(_ row: Row) -> some View {
        HStack(spacing: 7) {
            if row.hasNoLimit {
                Text(verbatim: row.title).font(.system(size: 13, weight: .medium)).lineLimit(1).padding(.leading, 3)
                Spacer(minLength: 0)
            } else {
                time(row)
            }
        }
        .frame(height: 48)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: row.title))
    }

    @ViewBuilder private func time(_ row: Row) -> some View {
        number(row, L("hours"), 3600, 24)
        unit(L("h"))
        number(row, L("minutes"), 60, 60, startsFocused: row.isNew)
        unit(L("min"))
        if hasSeconds {
            number(row, L("seconds"), 1, 60)
            unit(L("s"))
        }
        Spacer(minLength: 4)
        Button { delete(row) } label: { Image(systemName: "xmark.circle").font(.system(size: 15)) }
            .buttonStyle(WordButtonStyle(tone: \.secondary))
            .disabled(rows.count <= least)
            .opacity(rows.count <= least ? 0.4 : 1)
            .help(L("Delete"))
            .accessibilityLabel(Text(verbatim: L("Delete")))
    }

    private func unit(_ text: String) -> some View {
        Text(verbatim: text).font(.system(size: 12.5)).foregroundStyle(palette.secondary.color).lineLimit(1).fixedSize().accessibilityHidden(true)
    }

    private func number(_ row: Row, _ title: String, _ size: Int, _ count: Int, startsFocused: Bool = false) -> some View {
        NumberField(title: title, range: 0...(count - 1), value: Binding(
            get: { row.seconds / size % count },
            set: { value in
                var new = rows
                guard let index = new.firstIndex(where: { $0.id == row.id }) else { return }
                new[index].seconds += (value - new[index].seconds / size % count) * size
                change(new)
            }), size: .small, startsFocused: startsFocused)
    }

    /// Shows and saves the same rows: while a key is being handled, "rows" still gives back what it was before.
    private func change(_ new: [Row]) {
        rows = new
        // A time that is still zero is not one yet.
        save(new.filter { $0.seconds > 0 || $0.hasNoLimit }.map(\.seconds))
    }

    private func delete(_ row: Row) { change(rows.filter { $0.id != row.id }) }
}
