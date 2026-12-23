// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation
import IOKit.ps

/// Tells the charge and says when it changes.
@MainActor
protocol PowerSource: AnyObject {
    /// Nil: this Mac has no battery.
    var reading: PowerReading? { get }
    var onChange: (() -> Void)? { get set }
}

/// The battery of the Mac. macOS itself reports every change: nothing is polled.
@MainActor
final class BatteryPowerSource: PowerSource {
    var onChange: (() -> Void)?
    private var source: CFRunLoopSource?

    init() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let me = Unmanaged<BatteryPowerSource>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { me.onChange?() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    var reading: PowerReading? { Self.read() }

    static func read() -> PowerReading? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for item in list {
            guard let info = IOPSGetPowerSourceDescription(blob, item)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, info[kIOPSIsPresentKey] as? Bool != false,
                  let now = info[kIOPSCurrentCapacityKey] as? Int, let full = info[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return PowerReading(level: Int((Double(now) * 100 / Double(full)).rounded()), onBattery: info[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue)
        }
        return nil
    }
}

/// The trial mode: the charge is written in a file, "8 battery" or "50 power".
@MainActor
final class TrialPowerSource: PowerSource {
    var onChange: (() -> Void)?
    private let file: URL
    private var last: PowerReading?
    private var timer: Timer?

    init(file: URL) {
        self.file = file
        last = reading
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = self.reading
                if now != self.last {
                    self.last = now
                    self.onChange?()
                }
            }
        }
    }

    var reading: PowerReading? {
        guard let words = (try? String(contentsOf: file, encoding: .utf8))?.split(whereSeparator: \.isWhitespace),
              words.count == 2, let level = Int(words[0]) else { return nil }
        return PowerReading(level: level, onBattery: words[1] == "battery")
    }
}
