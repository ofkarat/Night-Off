// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import CoreAudio

/// A program that plays sound right now.
struct SoundingApp: Equatable {
    let pid: pid_t
    let name: String
    var bundleID: String?
}

/// Asks Core Audio which programs have a running output stream.
enum AudioActivity {
    /// What does not play by itself: programs that only pass the sound of others on and keep their stream open
    /// all the time, and the short sounds of macOS, such as those of notifications.
    static let bystanders = ["com.ofkarat.tandemsound", "com.ab.tandemsound", "com.apple.systemsoundserverd", "systemsoundserverd", "com.apple.powerchime"]

    static func isBystander(_ bundleID: String?) -> Bool {
        guard let bundleID = bundleID?.lowercased() else { return false }
        return bystanders.contains { bundleID == $0 || bundleID.hasPrefix($0 + ".") }
    }

    static func soundingApps() -> [SoundingApp] {
        let own = getpid()
        return AudioObjects.objects(AudioObjects.system, AudioObjects.address(kAudioHardwarePropertyProcessObjectList)).compactMap { object in
            guard AudioObjects.value(object, AudioObjects.address(kAudioProcessPropertyIsRunningOutput), as: UInt32.self) == 1,
                  let pid = AudioObjects.value(object, AudioObjects.address(kAudioProcessPropertyPID), as: pid_t.self), pid != own else { return nil }
            let bundleID = AudioObjects.string(object, AudioObjects.address(kAudioProcessPropertyBundleID))
            let name = name(pid: pid, bundleID: bundleID)
            guard !isBystander(bundleID), !isBystander(name) else { return nil }
            return SoundingApp(pid: pid, name: name, bundleID: bundleID)
        }
    }

    /// The program's name: helpers are named after the app they live in.
    private static func name(pid: pid_t, bundleID: String?) -> String {
        if bundleID == "com.apple.WebKit.GPU" { return "Safari / WebKit" }
        var buffer = [CChar](repeating: 0, count: 4096)
        if proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 {
            let path = String(cString: buffer)
            if let app = path.components(separatedBy: "/").first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        }
        return NSRunningApplication(processIdentifier: pid)?.localizedName ?? bundleID ?? "PID \(pid)"
    }
}
