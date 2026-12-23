// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import CoreAudio
import Foundation

/// A sound output as it was before Night Off silenced it.
struct SavedOutput: Codable, Equatable {
    /// Stays the same after the device is connected again; the number of a Core Audio object does not.
    var uid: String
    var name: String
    /// The mute switches that were off.
    var mutes: [UInt32] = []
    /// Where there is no mute switch: the volumes, 0…1.
    var volumes: [UInt32: Float] = [:]
}

enum OutputReturn: Equatable {
    case done
    /// The device is not connected.
    case missing
    case failed
}

/// Silences the outputs that can be heard and gives them back.
enum AudioOutputs {
    /// The current output and every output with sound on it, except those that are silent already.
    static func audible() -> [SavedOutput] {
        var devices: [AudioObjectID] = []
        if let current = AudioObjects.value(AudioObjects.system, AudioObjects.address(kAudioHardwarePropertyDefaultOutputDevice), as: AudioObjectID.self), current != 0 {
            devices.append(current)
        }
        devices += AudioObjects.objects(AudioObjects.system, AudioObjects.address(kAudioHardwarePropertyDevices)).filter { device in
            channels(device) > 0
                && AudioObjects.value(device, AudioObjects.address(kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeOutput), as: UInt32.self) == 1
        }
        var seen: Set<AudioObjectID> = []
        return devices.flatMap(parts).filter { seen.insert($0).inserted }.compactMap(state)
    }

    /// A combined device has no switches of its own: its parts do.
    private static func parts(_ device: AudioObjectID) -> [AudioObjectID] {
        let kind = AudioObjects.value(device, AudioObjects.address(kAudioObjectPropertyClass), as: AudioClassID.self)
        guard kind == kAudioAggregateDeviceClassID else { return [device] }
        let inside = AudioObjects.objects(device, AudioObjects.address(kAudioAggregateDevicePropertyActiveSubDeviceList))
        return [device] + inside.filter { channels($0) > 0 }
    }

    /// Nil: silent already, or there is nothing to silence it with.
    private static func state(_ device: AudioObjectID) -> SavedOutput? {
        guard let uid = AudioObjects.string(device, AudioObjects.address(kAudioDevicePropertyDeviceUID)) else { return nil }
        var saved = SavedOutput(uid: uid, name: AudioObjects.string(device, AudioObjects.address(kAudioObjectPropertyName)) ?? uid)
        let switches = elements(device).filter { AudioObjects.isSettable(device, mute($0)) }
        if !switches.isEmpty {
            saved.mutes = switches.filter { AudioObjects.value(device, mute($0), as: UInt32.self) == 0 }
            return saved.mutes.isEmpty ? nil : saved
        }
        for element in elements(device) where AudioObjects.isSettable(device, volume(element)) {
            if let level = AudioObjects.value(device, volume(element), as: Float.self), level > 0 { saved.volumes[element] = level }
        }
        return saved.volumes.isEmpty ? nil : saved
    }

    static func silence(_ output: SavedOutput) -> Bool {
        guard let device = device(uid: output.uid) else { return false }
        var done = true
        for element in output.mutes { done = AudioObjects.set(device, mute(element), UInt32(1)) && done }
        for element in output.volumes.keys { done = AudioObjects.set(device, volume(element), Float(0)) && done }
        return done
    }

    /// What the user has changed in the meantime stays as it is.
    static func giveBack(_ output: SavedOutput) -> OutputReturn {
        guard let device = device(uid: output.uid) else { return .missing }
        var done = true
        for element in output.mutes where AudioObjects.value(device, mute(element), as: UInt32.self) == 1 {
            done = AudioObjects.set(device, mute(element), UInt32(0)) && done
        }
        for (element, level) in output.volumes where (AudioObjects.value(device, volume(element), as: Float.self) ?? 1) < 0.001 {
            done = AudioObjects.set(device, volume(element), level) && done
        }
        return done ? .done : .failed
    }

    // MARK: Devices

    private static func mute(_ element: UInt32) -> AudioObjectPropertyAddress { AudioObjects.address(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, element) }
    private static func volume(_ element: UInt32) -> AudioObjectPropertyAddress { AudioObjects.address(kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyScopeOutput, element) }

    /// The main control when there is one, otherwise the channels.
    private static func elements(_ device: AudioObjectID) -> [UInt32] {
        if AudioObjects.isSettable(device, mute(0)) || AudioObjects.isSettable(device, volume(0)) { return [0] }
        let count = channels(device)
        return count > 0 ? Array(1...UInt32(count)) : []
    }

    private static func channels(_ device: AudioObjectID) -> Int {
        var property = AudioObjects.address(kAudioDevicePropertyStreamConfiguration, kAudioObjectPropertyScopeOutput)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &property, 0, nil, &size) == noErr, size >= UInt32(MemoryLayout<AudioBufferList>.size) else { return 0 }
        let memory = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { memory.deallocate() }
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, memory) == noErr else { return 0 }
        return UnsafeMutableAudioBufferListPointer(memory.assumingMemoryBound(to: AudioBufferList.self)).reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private static func device(uid: String) -> AudioObjectID? {
        AudioObjects.objects(AudioObjects.system, AudioObjects.address(kAudioHardwarePropertyDevices)).first {
            AudioObjects.string($0, AudioObjects.address(kAudioDevicePropertyDeviceUID)) == uid
        }
    }
}
