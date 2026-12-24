// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// A new version: what is in it, and the way it comes in. A sheet of the window that is open.
struct UpdateView: View {
    @ObservedObject var updates: UpdateController
    let icon: AppIcon
    /// "Later": this version does not come up by itself again.
    let close: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        SheetFace(width: 348) {
            HStack(spacing: 16) {
                AppIconView(icon: icon, side: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: L("Version %@ is available", updates.found?.version.text ?? "")).font(.system(size: 17, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Text(verbatim: L("You have version %@", updates.current.text)).font(.system(size: 12.5)).foregroundStyle(palette.secondary.color)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            middle.padding(.top, 16)
            HStack(spacing: 10) { buttons }.padding(.top, 18)
        }
    }

    @ViewBuilder private var middle: some View {
        switch updates.stage {
        case .offer:
            if let news = updates.found?.news(in: Loc.code), !news.isEmpty { description(news) }
        case .downloading(let part):
            progress(L("Downloading…"), part)
        case .installing:
            progress(L("Installing…"), 1)
        case .failed(let failure):
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: failure == .download ? L("The new version could not be downloaded.") : L("The new version did not pass the check and was not installed."))
                    .font(.system(size: 13, weight: .medium))
                Text(verbatim: L("Nothing has changed. You can download it yourself from the releases page.")).font(.system(size: 12.5)).foregroundStyle(palette.secondary.color)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func description(_ notes: [String]) -> some View {
        // The text comes from the release and is as long as it is: only a very long one has to be scrolled.
        ViewThatFits(in: .vertical) {
            lines(notes)
            ScrollView(.vertical) { lines(notes) }
        }
        .frame(maxHeight: 330)
        .fixedSize(horizontal: false, vertical: true)
        .direction(of: notes.joined())
        .background(palette.button.color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func lines(_ notes: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                if note.hasPrefix(Release.point) {
                    Point(String(note.dropFirst(Release.point.count)))
                } else {
                    Text(verbatim: note).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
    }

    private func progress(_ title: String, _ part: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: title)
                Spacer()
                if part < 1 { Text(verbatim: Fmt.percent(Int(part * 100))).monospacedDigit().foregroundStyle(palette.secondary.color) }
            }
            .font(.system(size: 13, weight: .medium))
            Capsule().fill(palette.button.color)
                .overlay(alignment: .leading) {
                    GeometryReader { area in Capsule().fill(palette.on.gradient).frame(width: max(area.size.width * part, 6)) }
                }
                .clipShape(Capsule())
                .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: Fmt.percent(Int(part * 100))))
    }

    @ViewBuilder private var buttons: some View {
        switch updates.stage {
        case .offer:
            button(L("Later"), close)
            Spacer()
            // This copy cannot be changed: the page with the releases has been opened instead.
            Button { if !updates.install() { close() } } label: { Text(verbatim: L("Update")) }
                .buttonStyle(StartButtonStyle(height: 34, wide: false))
                .keyboardShortcut(.defaultAction)
        case .downloading:
            button(L("Cancel")) { updates.cancelInstalling() }
            Spacer()
        case .installing:
            Spacer().frame(height: 34)
        case .failed:
            button(L("Close"), close)
            Spacer()
            Button { updates.openReleases(); close() } label: { Text(verbatim: L("Releases page")) }
                .buttonStyle(ChipButtonStyle(height: 34, wide: false, bordered: true))
        }
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(verbatim: title) }
            .buttonStyle(ChipButtonStyle(height: 34, wide: false, bordered: true))
            .keyboardShortcut(.cancelAction)
    }
}
