// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// Where the panel stands: under its sign, as a whole on the screen.
enum PanelPlace {
    static let margin: CGFloat = 8, gap: CGFloat = 6

    static func frame(_ size: CGSize, under sign: CGRect, on screen: CGRect) -> CGRect {
        let x = min(max(sign.midX - size.width / 2, screen.minX + margin), screen.maxX - size.width - margin)
        let top = min(sign.minY, screen.maxY) - gap
        return CGRect(x: x.rounded(), y: max(top - size.height, screen.minY + margin).rounded(), width: size.width, height: size.height)
    }
}

/// The panel under the moon. It takes the keyboard but does not bring the app to the front, so a film goes on under it.
@MainActor
final class PanelController {
    private let makeContent: () -> LivePanel
    private var panel: NSPanel?
    private var place: (sign: CGRect, screen: CGRect) = (.zero, .zero)
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var monitor: Any?
    private var closed = Date.distantPast
    /// It is about to open.
    var onOpen: (() -> Void)?
    /// It has opened or closed.
    var onChange: (() -> Void)?

    init(content: @escaping () -> LivePanel) { makeContent = content }

    var isShown: Bool { panel != nil }

    /// "sign": the place of the moon on the screen.
    func toggle(under sign: CGRect, on screen: NSScreen) {
        // The same click has just closed it by taking the keyboard away.
        guard panel == nil, Date().timeIntervalSince(closed) > 0.25 else { return close() }
        onOpen?()
        place = (sign, screen.visibleFrame)
        let new = KeyPanel(contentRect: CGRect(x: 0, y: 0, width: PanelView.width, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        new.isFloatingPanel = true
        new.level = .popUpMenu
        new.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        new.hidesOnDeactivate = false
        new.isReleasedWhenClosed = false
        new.isOpaque = false
        new.backgroundColor = .clear
        new.hasShadow = true
        new.animationBehavior = .utilityWindow
        new.title = "Night Off"
        new.onCancel = { [weak self] in self?.close() }
        let content = NSHostingView(rootView: makeContent().modifier(Measured { [weak self] in self?.fit($0) }))
        content.sizingOptions = []
        new.contentView = content
        panel = new
        fit(content.fittingSize)
        if DryRun.staysInBackground { new.orderFrontRegardless() } else { new.makeKeyAndOrderFront(nil) }
        // No field is being edited until the user chooses one.
        DispatchQueue.main.async { new.makeFirstResponder(nil) }
        watch(new)
        onChange?()
    }

    func close() {
        guard let old = panel else { return }
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        panel = nil
        closed = Date()
        old.orderOut(nil)
        // Nothing of it stays in memory.
        old.contentView = nil
        onChange?()
    }

    /// The upper edge stays where it is.
    private func fit(_ size: CGSize) {
        guard let panel, size.height > 0 else { return }
        panel.setFrame(PanelPlace.frame(size, under: place.sign, on: place.screen), display: true)
        panel.invalidateShadow()
    }

    /// A click elsewhere, another desktop or other displays: the panel goes away.
    private func watch(_ panel: NSPanel) {
        func observe(_ center: NotificationCenter, _ name: Notification.Name, _ object: Any? = nil) {
            observers.append((center, center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }))
        }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.activeSpaceDidChangeNotification)
        observe(.default, NSApplication.didChangeScreenParametersNotification)
        if !DryRun.staysInBackground { observe(.default, NSWindow.didResignKeyNotification, panel) }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private final class KeyPanel: NSPanel {
        var onCancel: (() -> Void)?
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
        override func cancelOperation(_ sender: Any?) { onCancel?() }
    }

    /// Tells the height of the content, which changes with what is on.
    private struct Measured: ViewModifier {
        let report: (CGSize) -> Void

        func body(content: Content) -> some View {
            content
                .background(GeometryReader { area in Color.clear.onChange(of: area.size, initial: true) { report(area.size) } })
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}
