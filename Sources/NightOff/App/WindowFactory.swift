// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// Builds the two windows. The checks of the layout use it as well.
@MainActor
enum WindowFactory {
    static func main(_ view: MainView) -> NSWindow {
        let window = make(view, title: "Night Off", size: MainView.size)
        window.isMovableByWindowBackground = true
        return window
    }

    static func settings(_ view: SettingsView) -> NSWindow {
        let window = make(view, title: view.navigation.tab.title, size: SettingsView.size, style: .resizable), smallest = SettingsView.smallest
        window.minSize = smallest
        // macOS adds the height of the toolbar to whatever it is given.
        window.floor = CGSize(width: smallest.width, height: smallest.height - (window.minSize.height - smallest.height))
        window.minSize = window.floor
        return window
    }

    /// The window has the size it is given, whatever its content is.
    private static func make<Content: View>(_ view: Content, title: String, size: CGSize, style: NSWindow.StyleMask = []) -> TurnedWindow {
        let frame = CGRect(origin: .zero, size: size)
        let window = TurnedWindow(contentRect: frame, styleMask: style.union([.titled, .closable, .miniaturizable, .fullSizeContentView]), backing: .buffered, defer: true)
        window.title = title
        // The empty toolbar gives the title bar the height of the header.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        // The green button makes the window larger, not full-screen.
        window.collectionBehavior = [.fullScreenNone]
        let content = NSHostingController(rootView: view)
        content.sizingOptions = []
        // The content reaches under the title bar and draws the header there itself.
        content.safeAreaRegions = []
        content.view.frame = frame
        // Comes last and in its final size: the page is laid out only once.
        window.contentViewController = content
        window.setFrame(frame, display: false)
        turn(window)
        return window
    }

    /// The title bar with its buttons follows the direction of the language, also when the language is changed on the fly.
    static func turn(_ window: NSWindow?) {
        let direction: NSUserInterfaceLayoutDirection = Loc.isRightToLeft ? .rightToLeft : .leftToRight
        guard let window, let frame = window.contentView?.superview else { return }
        let isTurned = frame.userInterfaceLayoutDirection != direction
        frame.userInterfaceLayoutDirection = direction
        // The buttons move only when the title bar is built anew.
        if isTurned, window.isVisible { window.toolbar = NSToolbar() }
    }

    /// A window for a sheet; Esc is up to the buttons inside.
    static func sheet<Content: View>(_ view: Content) -> NSWindow {
        let content = NSHostingController(rootView: view)
        content.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: content)
        window.styleMask = [.titled, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        return window
    }
}

private final class TurnedWindow: NSWindow {
    /// SwiftUI sets both sizes to zero as soon as the window is shown: they never go below this one.
    var floor = CGSize.zero
    override var minSize: NSSize { get { super.minSize } set { super.minSize = raised(newValue) } }
    override var contentMinSize: NSSize { get { super.contentMinSize } set { super.contentMinSize = raised(newValue) } }
    private func raised(_ size: NSSize) -> NSSize { NSSize(width: max(size.width, floor.width), height: max(size.height, floor.height)) }

    /// A click ends the typing. The number that has been clicked takes the keyboard again by itself.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, firstResponder !== self { makeFirstResponder(nil) }
        super.sendEvent(event)
    }

    override var windowTitlebarLayoutDirection: NSUserInterfaceLayoutDirection { Loc.isRightToLeft ? .rightToLeft : .leftToRight }
}
