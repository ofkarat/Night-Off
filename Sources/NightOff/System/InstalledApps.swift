// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

/// The programs of this Mac, for choosing which of them to quit.
@MainActor
final class InstalledApps: ObservableObject {
    struct App: Identifiable, Equatable {
        let id: String
        let name: String
        let url: URL
        var isOpen = false
        var choice: ChosenApp { ChosenApp(id: id, name: name) }
    }

    /// The open ones first, each part by name.
    @Published private(set) var all: [App]

    private var icons: [String: NSImage] = [:]
    private var isReady = false

    /// The snapshots show programs of their own.
    init(_ apps: [App]? = nil) {
        all = apps ?? []
        isReady = apps != nil
    }

    /// Reading the folders takes a moment, so it happens in the background.
    func look() {
        guard !isReady else { return }
        let open = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated }
        let running = open.compactMap { app in app.bundleIdentifier.flatMap { id in app.bundleURL.map { App(id: id, name: app.localizedName ?? id, url: $0, isOpen: true) } } }
        Task {
            let found = await Task.detached(priority: .userInitiated) { Self.find() }.value
            let list = Self.sorted(found: found, running: running)
            if list != all { all = list }
        }
    }

    /// Night Off itself and Finder are never asked to quit, so they are not offered.
    static func sorted(found: [App], running: [App], own: String = Bundle.main.bundleIdentifier ?? "com.ab.nightoff") -> [App] {
        var seen: Set<String> = [own, "com.apple.finder"]
        // A program may be open from anywhere, not only from the folder with programs.
        let everything = (running + found).filter { seen.insert($0.id).inserted }
        return everything.sorted { $0.isOpen != $1.isOpen ? $0.isOpen : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    nonisolated private static func find() -> [App] {
        let files = FileManager.default
        var found: [App] = []
        func look(_ folder: URL, _ depth: Int) {
            for url in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? [] {
                if url.pathExtension == "app" {
                    guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { continue }
                    // What has no place in the Dock is never quit.
                    guard bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true, bundle.object(forInfoDictionaryKey: "LSUIElement") as? Bool != true else { continue }
                    let name = files.displayName(atPath: url.path)
                    found.append(App(id: id, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name, url: url))
                } else if depth > 0, (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                    look(url, depth - 1)
                }
            }
        }
        look(URL(fileURLWithPath: "/Applications"), 1)
        look(files.homeDirectoryForCurrentUser.appendingPathComponent("Applications"), 1)
        look(URL(fileURLWithPath: "/System/Applications"), 1)
        // Safari lives in a place of its own.
        look(URL(fileURLWithPath: "/System/Cryptexes/App/System/Applications"), 0)
        return found
    }

    func icon(_ id: String) -> NSImage {
        if let ready = icons[id] { return ready }
        let path = all.first { $0.id == id }?.url.path ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?.path
        let image = path.map(NSWorkspace.shared.icon(forFile:)) ?? NSWorkspace.shared.icon(for: .application)
        icons[id] = image
        return image
    }
}
