// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The system-wide "Pause" command (the one Control Center sends). Never "Play/Pause": that one could start
/// something already paused. MediaRemote is a private framework, so it is loaded at run time and checked.
///
/// macOS 15.4 closed reading "Now Playing" to other apps; commands still work (checked on macOS 27.3) and need
/// no permission. The command goes to the program macOS considers active in Now Playing.
enum PlaybackControl {
    private typealias SendCommand = @convention(c) (UInt32, CFDictionary?) -> Bool
    private static let pauseCommand: UInt32 = 1

    private static let sendCommand: SendCommand? = {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        guard let handle = dlopen(path, RTLD_NOW), let symbol = dlsym(handle, "MRMediaRemoteSendCommand") else { return nil }
        return unsafeBitCast(symbol, to: SendCommand.self)
    }()

    static var isAvailable: Bool { sendCommand != nil }

    /// True when macOS has accepted the command.
    static func pause() -> Bool { sendCommand?(pauseCommand, nil) ?? false }
}
