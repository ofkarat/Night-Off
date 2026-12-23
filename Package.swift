// swift-tools-version:5.9
// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import PackageDescription

// For editing in Xcode or another editor. The app itself is built by Scripts/build.sh, which works
// with the Command Line Tools alone.
let package = Package(
    name: "NightOff",
    platforms: [.macOS("14.2")],
    products: [
        .executable(name: "NightOff", targets: ["NightOff"]),
    ],
    targets: [
        .executableTarget(
            name: "NightOff",
            path: "Sources/NightOff"
        ),
    ]
)
