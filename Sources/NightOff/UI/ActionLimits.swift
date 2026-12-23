// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// What this Mac cannot do, with the reason. Asked anew when a window comes to the front, not at every redraw.
@MainActor
final class ActionLimits: ObservableObject {
    enum Problem {
        case noBluetoothFunction, bluetoothDenied, noWiFi, wifiNeedsPassword, noLock

        var text: String {
            switch self {
            case .noBluetoothFunction: return L("This macOS does not let apps turn Bluetooth off")
            case .bluetoothDenied: return L("Allow Night Off to use Bluetooth in System Settings, Privacy & Security")
            case .noWiFi: return L("This Mac has no Wi-Fi")
            case .wifiNeedsPassword: return L("To turn Wi-Fi off, macOS asks for an administrator password")
            case .noLock: return L("This macOS does not let apps lock the screen: the password after sleep does it instead")
            }
        }
    }

    @Published private(set) var problems: [NightAction: Problem] = [:]
    /// CoreWLAN loses a few bytes of memory at every such question, so it is not asked each time a window comes to the front.
    private var wifiPassword: (isNeeded: Bool, asked: Date)?

    /// The snapshots show the problems of other Macs.
    init(problems: [NightAction: Problem]? = nil) {
        if let problems { self.problems = problems } else { refresh() }
    }

    func refresh() {
        var found: [NightAction: Problem] = [:]
        if !BluetoothPower.isAvailable { found[.bluetooth] = .noBluetoothFunction } else if BluetoothPower.isDenied { found[.bluetooth] = .bluetoothDenied }
        if !WiFiPower.isAvailable { found[.wifi] = .noWiFi } else if wifiNeedsPassword { found[.wifi] = .wifiNeedsPassword }
        if !ScreenLock.isAvailable { found[.lock] = .noLock }
        if found != problems { problems = found }
    }

    private var wifiNeedsPassword: Bool {
        if let known = wifiPassword, abs(known.asked.timeIntervalSinceNow) < 600 { return known.isNeeded }
        let isNeeded = WiFiPower.needsPassword
        wifiPassword = (isNeeded, Date())
        return isNeeded
    }

    /// What will really be done, in the order of the buttons.
    func possible(_ actions: [NightAction]) -> [NightAction] { actions.filter { problems[$0] == nil } }

    /// Permissions are asked for here, when something is turned on, and never at night. "turnOff" is called when the answer is no.
    func allow(_ action: NightAction, orElse turnOff: @escaping @MainActor () -> Void) {
        guard action == .bluetooth, !DryRun.isOn else { return }
        BluetoothPower.askForPermission { [weak self] in
            if !BluetoothPower.isAllowed { turnOff() }
            self?.refresh()
        }
    }
}
