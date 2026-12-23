// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import CoreBluetooth
import IOKit

/// Turns Bluetooth off and on. The functions belong to IOBluetooth but are not in its public headers,
/// so they are looked up at run time and checked.
@MainActor
enum BluetoothPower {
    private typealias Set = @convention(c) (Int32) -> Void
    private typealias Get = @convention(c) () -> Int32

    private static let functions: (set: Set, get: Get)? = {
        let path = "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"
        guard let handle = dlopen(path, RTLD_NOW),
              let set = dlsym(handle, "IOBluetoothPreferenceSetControllerPowerState"),
              let get = dlsym(handle, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        return (unsafeBitCast(set, to: Set.self), unsafeBitCast(get, to: Get.self))
    }()

    static var isAvailable: Bool { functions != nil }

    /// Nil: this macOS has no such function.
    static var isOn: Bool? { functions.map { $0.get() != 0 } }

    /// True when Bluetooth has really changed its state.
    static func set(_ on: Bool) async -> Bool {
        guard let functions else { return false }
        functions.set(on ? 1 : 0)
        for _ in 0..<25 {
            if (functions.get() != 0) == on { return true }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return false
    }

    // MARK: Permission

    /// Without the permission nothing is touched: macOS would put its question on the screen at night.
    static var isAllowed: Bool { CBManager.authorization == .allowedAlways }
    static var isDenied: Bool { [.denied, .restricted].contains(CBManager.authorization) }

    private static var asking: Asking?

    /// Asks for the permission when the switch is turned on. Calls back when the user has answered.
    static func askForPermission(_ done: @escaping () -> Void) {
        guard CBManager.authorization == .notDetermined else { return done() }
        asking = Asking {
            asking = nil
            done()
        }
    }

    private final class Asking: NSObject, CBCentralManagerDelegate {
        private var manager: CBCentralManager?
        private var done: (() -> Void)?

        init(done: @escaping () -> Void) {
            self.done = done
            super.init()
            manager = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
        }

        func centralManagerDidUpdateState(_ central: CBCentralManager) {
            guard CBManager.authorization != .notDetermined, let done else { return }
            self.done = nil
            DispatchQueue.main.async { done() }
        }
    }

    // MARK: Keyboard

    /// Without a built-in keyboard a sleeping Mac with Bluetooth off is woken with the power button.
    static let hasBuiltInKeyboard: Bool = {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDDevice"), &iterator) == KERN_SUCCESS else { return true }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func number(_ key: String) -> Int? {
                (IORegistryEntryCreateCFProperty(service, key as CFString, nil, 0)?.takeRetainedValue() as? NSNumber)?.intValue
            }
            if number("PrimaryUsagePage") == 1, number("PrimaryUsage") == 6, number("Built-In") == 1 { return true }
        }
        return false
    }()
}
