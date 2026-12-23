// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import CoreAudio
import Foundation

/// Reading and changing the properties of Core Audio objects.
enum AudioObjects {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                        _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func has(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress) -> Bool {
        var property = property
        return AudioObjectHasProperty(object, &property)
    }

    static func isSettable(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress) -> Bool {
        var property = property
        var answer: DarwinBoolean = false
        return AudioObjectHasProperty(object, &property) && AudioObjectIsPropertySettable(object, &property, &answer) == noErr && answer.boolValue
    }

    static func value<T: ExpressibleByIntegerLiteral>(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress, as type: T.Type = T.self) -> T? {
        var property = property
        var value: T = 0
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &property, 0, nil, &size, $0) }
        return status == noErr ? value : nil
    }

    static func set<T>(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var property = property
        return withUnsafePointer(to: value) { AudioObjectSetPropertyData(object, &property, 0, nil, UInt32(MemoryLayout<T>.size), $0) } == noErr
    }

    static func string(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress) -> String? {
        var property = property
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static func objects(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress) -> [AudioObjectID] {
        var property = property
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &property, 0, nil, &size) == noErr, size > 0 else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &property, 0, nil, &size, &list) == noErr else { return [] }
        return Array(list.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }
}
