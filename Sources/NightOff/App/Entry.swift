// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

#if !NIGHTOFF_TESTS
import AppKit

@main
enum Entry {
    @MainActor static func main() {
        guard SingleInstance.acquire() else {
            SingleInstance.showTheOtherCopy()
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif
