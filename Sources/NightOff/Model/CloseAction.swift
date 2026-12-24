// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// What the red button of the main window does.
enum CloseAction: String, CaseIterable {
    /// The icon leaves the Dock, and the app waits in the menu bar.
    case menuBar
    /// The icon stays in the Dock with its dot, as with most apps.
    case dock
    case quit

    /// The user with the red button or Command-W, or the app itself when the panel takes the place of the windows.
    enum Closer { case user, app }

    enum Outcome {
        case close, quit
        /// A timer runs: the window stays until the user has answered.
        case ask
    }

    /// What closing a window comes to.
    func outcome(for window: WindowPlaces.Kind, hasTimer: Bool, closedBy closer: Closer) -> Outcome {
        guard self == .quit, window == .main, closer == .user else { return .close }
        return hasTimer ? .ask : .quit
    }
}
