// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A list of times that can be changed, moved, added and deleted: the buttons of a section or of the panel.
struct TimeList: View {
    struct Row: Identifiable, Equatable {
        let id = UUID()
        var seconds: Int
        var isNew = false
    }

    let limit: Int
    /// The last ones cannot be deleted.
    var least = 0
    var hasSeconds = false
    /// A row that is always there and comes last.
    var last: String?
    let save: ([Int]) -> Void
    /// What is on the page: a new or half-typed row is here but not in the settings yet.
    @Binding var rows: [Row]
    @Environment(\.palette) private var palette

    static func rows(_ times: [Int]) -> [Row] { times.map { Row(seconds: $0) } }

    var body: some View {
        if !rows.isEmpty || last != nil {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    ReorderRows(ids: rows.map(\.id), name: { id in rows.first { $0.id == id }.map { Fmt.exact($0.seconds) } ?? "" }, move: { from, to in
                        rows.insert(rows.remove(at: from), at: to)
                        store()
                    }) { id in
                        if let row = rows.first(where: { $0.id == id }) { line(row) }
                    }
                    if let last {
                        if !rows.isEmpty { Divide().padding(.horizontal, 14) }
                        Text(verbatim: last)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.secondary.color)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.leading, 44)
                    }
                }
            }
        }
    }

    /// "Add" under the list.
    static func addButton(_ rows: Binding<[Row]>, limit: Int) -> some View {
        Button { rows.wrappedValue.append(Row(seconds: 0, isNew: true)) } label: {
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
        .frame(height: 48)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: Fmt.exact(row.seconds)))
    }

    private func unit(_ text: String) -> some View {
        Text(verbatim: text).font(.system(size: 12.5)).foregroundStyle(palette.secondary.color).lineLimit(1).fixedSize().accessibilityHidden(true)
    }

    private func number(_ row: Row, _ title: String, _ size: Int, _ count: Int, startsFocused: Bool = false) -> some View {
        NumberField(title: title, range: 0...(count - 1), value: Binding(
            get: { row.seconds / size % count },
            set: { value in
                guard let index = rows.firstIndex(where: { $0.id == row.id }) else { return }
                rows[index].seconds += (value - rows[index].seconds / size % count) * size
                store()
            }), size: .small, startsFocused: startsFocused)
    }

    private func store() { save(rows.map(\.seconds)) }

    private func delete(_ row: Row) {
        rows.removeAll { $0.id == row.id }
        store()
    }
}
