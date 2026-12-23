// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import CoreWLAN
import Foundation

/// Turns Wi-Fi off and on. Never asks for a password: where macOS wants one, the action is not offered.
enum WiFiPower {
    static var isAvailable: Bool { !(CWWiFiClient.shared().interfaces() ?? []).isEmpty }

    /// The "Turn Wi-Fi on or off" option of the network settings: an administrator has to confirm it.
    static var needsPassword: Bool {
        (CWWiFiClient.shared().interfaces() ?? []).contains { $0.configuration()?.requireAdministratorForPower == true }
    }

    /// The interfaces that are on now.
    static func switchedOn() -> [String] {
        (CWWiFiClient.shared().interfaces() ?? []).filter { $0.powerOn() }.compactMap(\.interfaceName)
    }

    /// Nil when done, otherwise the reason of the failure.
    static func set(_ on: Bool, _ name: String) async -> String? {
        guard !needsPassword else { return "macOS: administrator password required" }
        return await Task.detached { () -> String? in
            guard let interface = CWWiFiClient.shared().interface(withName: name) else { return "\(name)?" }
            var reasons: [String] = []
            do { try interface.setPower(on) } catch { reasons.append(error.localizedDescription) }
            if await reached(on, interface) { return nil }
            let answer = CommandLineTool.output("/usr/sbin/networksetup", ["-setairportpower", name, on ? "on" : "off"])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !answer.isEmpty { reasons.append("networksetup: " + answer) }
            if await reached(on, interface) { return nil }
            return reasons.isEmpty ? "CoreWLAN" : reasons.joined(separator: "; ")
        }.value
    }

    private static func reached(_ on: Bool, _ interface: CWInterface) async -> Bool {
        for _ in 0..<15 {
            if interface.powerOn() == on { return true }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return false
    }
}
