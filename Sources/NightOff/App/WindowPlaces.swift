// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit

/// Where a window belongs. Plain arithmetic, so that the tests can try any set of displays.
enum WindowPlace {
    struct Display: Equatable {
        var frame: CGRect
        /// Without the menu bar and the Dock.
        var visible: CGRect
    }

    /// The first time in the middle of the main display, later where the user left it, and always as a whole on a display.
    static func frame(saved: CGRect?, size: CGSize, displays: [Display], main: Display) -> CGRect {
        guard let saved else {
            let room = main.visible, size = limited(size, room)
            return CGRect(x: (room.midX - size.width / 2).rounded(), y: (room.midY - size.height / 2).rounded(), width: size.width, height: size.height)
        }
        let room = home(of: saved, displays)?.visible ?? main.visible, size = limited(size, room)
        // The upper edge is what the eye remembers.
        let x = min(max(saved.minX, room.minX), room.maxX - size.width)
        let y = min(max(saved.maxY - size.height, room.minY), room.maxY - size.height)
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    private static func limited(_ size: CGSize, _ room: CGRect) -> CGSize {
        CGSize(width: min(size.width, room.width), height: min(size.height, room.height))
    }

    /// The display with the largest part of the window; the nearest one when its own is gone.
    private static func home(of frame: CGRect, _ displays: [Display]) -> Display? {
        func shared(_ display: Display) -> CGFloat {
            let part = display.frame.intersection(frame)
            return part.isNull ? 0 : part.width * part.height
        }
        func distance(_ display: Display) -> CGFloat {
            let area = display.frame
            let x = max(area.minX - frame.midX, 0, frame.midX - area.maxX), y = max(area.minY - frame.midY, 0, frame.midY - area.maxY)
            return x * x + y * y
        }
        if let best = displays.max(by: { shared($0) < shared($1) }), shared(best) > 0 { return best }
        return displays.min { distance($0) < distance($1) }
    }
}

/// Remembers where the two windows stand and puts them back there.
@MainActor
final class WindowPlaces {
    enum Kind: String, CaseIterable {
        case main = "mainWindow", settings = "settingsWindow"

        @MainActor var size: CGSize { self == .main ? MainView.size : SettingsView.size }
        /// The size of the main window is always the same.
        var isResizable: Bool { self == .settings }
    }

    private let defaults: UserDefaults
    /// The displays the user's last move was made with. macOS moves windows itself when a display goes away: that is not remembered.
    private var known = WindowPlaces.frames
    private var isPlacing = false

    init(defaults: UserDefaults) { self.defaults = defaults }

    private static var frames: [CGRect] { NSScreen.screens.map(\.frame) }

    func saved(_ kind: Kind) -> CGRect? {
        guard let text = defaults.string(forKey: kind.rawValue) else { return nil }
        let frame = NSRectFromString(text)
        return frame.width > 0 && frame.height > 0 ? frame : nil
    }

    /// Before the window is shown, and when the displays or the Dock have changed.
    func place(_ window: NSWindow, _ kind: Kind) {
        let displays = NSScreen.screens.map { WindowPlace.Display(frame: $0.frame, visible: $0.visibleFrame) }
        guard let first = displays.first else { return }
        let main = NSScreen.main.map { WindowPlace.Display(frame: $0.frame, visible: $0.visibleFrame) } ?? first
        let saved = saved(kind)
        var size = kind.size
        if kind.isResizable, let saved {
            size = CGSize(width: max(saved.width, window.minSize.width), height: max(saved.height, window.minSize.height))
        }
        let frame = WindowPlace.frame(saved: saved, size: size, displays: displays, main: main)
        guard frame != window.frame else { return }
        isPlacing = true
        window.setFrame(frame, display: true)
        isPlacing = false
    }

    /// The user has moved the window or changed its size.
    func remember(_ window: NSWindow, _ kind: Kind) {
        guard !isPlacing, window.isVisible, !window.isMiniaturized, Self.frames == known else { return }
        defaults.set(NSStringFromRect(window.frame), forKey: kind.rawValue)
    }

    /// The moves macOS makes on its own arrive around the notification: later ones are the user's again.
    func displaysChanged() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            known = Self.frames
        }
    }
}
