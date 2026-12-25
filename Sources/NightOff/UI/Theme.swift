// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import SwiftUI

/// The macOS 27 SDK turns "@State" into a macro whose plugin ships only with Xcode; the classic
/// property wrapper is still there, reachable through this alias (works with Command Line Tools).
typealias UIState = SwiftUI.State

/// Gives a window its theme, language and direction, and changes them on the fly.
struct Themed<Content: View>: View {
    @ObservedObject var settings: Settings
    /// The panel of the menu bar may have a theme of its own.
    var theme: KeyPath<Settings, Theme> = \.shownTheme
    @ViewBuilder var content: () -> Content
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let theme = settings[keyPath: theme]
        let palette = Palette(theme, increased: contrast == .increased, opaque: reduceTransparency)
        content()
            .environment(\.palette, palette)
            .environment(\.colorScheme, theme.isDark ? .dark : .light)
            .environment(\.locale, Loc.locale)
            .environment(\.layoutDirection, Loc.isRightToLeft ? .rightToLeft : .leftToRight)
            .foregroundStyle(palette.text.color)
            .tint(palette.accent.color)
            .background(WindowLook(isDark: theme.isDark))
    }
}

/// The parts macOS draws itself (the title bar, menus, selected text) follow the theme. The app as a whole keeps
/// the look of the system: that is how it knows when the system changes it.
private struct WindowLook: NSViewRepresentable {
    let isDark: Bool

    func makeNSView(context: Context) -> Carrier { Carrier() }
    func updateNSView(_ view: Carrier, context: Context) { view.isDark = isDark }

    final class Carrier: NSView {
        var isDark = true { didSet { apply() } }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); apply() }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private func apply() {
            let name: NSAppearance.Name = isDark ? .darkAqua : .aqua
            if let window, window.appearance?.name != name { window.appearance = NSAppearance(named: name) }
        }
    }
}

/// The background of the windows: a gradient, with a warm glow, northern lights, a forest or a few stars. Nothing in it moves,
/// so it is drawn once.
struct ThemeBackground: View {
    var body: some View {
        ZStack {
            Sky()
            Ground()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    struct Sky: View {
        @Environment(\.palette) private var palette

        var body: some View {
            ZStack {
                palette.window.gradient
                if let glow = palette.glow {
                    GeometryReader { area in
                        RadialGradient(colors: [glow.color, glow.color.opacity(0)], center: UnitPoint(x: 0.5, y: Palette.glowMiddle),
                                       startRadius: 0, endRadius: max(area.size.width, area.size.height) * Palette.glowReach)
                    }
                }
                if palette.theme.sky == .aurora, !palette.opaque { NorthernLights(strength: palette.increased ? 0.6 : 1) }
                if palette.theme.sky != .plain { Stars() }
            }
        }
    }

    /// What stands on the lower edge.
    struct Ground: View {
        @Environment(\.palette) private var palette
        var body: some View { if palette.theme.sky == .tale { FairyTale(strength: palette.opaque ? 0 : palette.increased ? 0.6 : 1) } }
    }

    private struct Stars: View {
        /// Place in the window, size in points, brightness.
        private static let all: [(x: Double, y: Double, size: Double, light: Double)] = [
            (0.58, 0.018, 1.8, 0.7), (0.71, 0.06, 1.4, 0.55), (0.88, 0.13, 2.0, 0.75), (0.47, 0.03, 1.2, 0.4), (0.018, 0.46, 1.4, 0.45),
            (0.97, 0.62, 1.4, 0.4), (0.30, 0.18, 1.2, 0.35), (0.95, 0.31, 1.2, 0.35), (0.03, 0.80, 1.2, 0.3), (0.60, 0.21, 1.4, 0.4),
        ]

        var body: some View {
            Canvas { context, size in
                for star in Self.all {
                    let place = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                    context.fill(Path(ellipseIn: place), with: .color(.white.opacity(star.light)))
                }
            }
        }
    }
}

/// A still light in the upper third: green on one side, blue on the other.
struct NorthernLights: View {
    let strength: Double

    /// The middle and the reach of each light as parts of the area, and its color.
    static let lights: [(x: Double, y: Double, width: Double, height: Double, tone: Tone)] = [
        (0.30, 0.212, 1.45, 0.175, Tone(0x2AEDB4, 0.31)), (1.02, 0.250, 0.62, 0.165, Tone(0x5F7CF0, 0.31)),
    ]
    /// Fades out softly, like a blurred stripe.
    static let fading: [(at: Double, part: Double)] = [(0, 1), (0.15, 0.93), (0.3, 0.74), (0.45, 0.5), (0.6, 0.28), (0.75, 0.11), (0.9, 0.02), (1, 0)]

    var body: some View {
        Canvas { context, size in
            for light in Self.lights {
                var place = context
                place.translateBy(x: light.x * size.width, y: light.y * size.height)
                place.scaleBy(x: light.width * size.width, y: light.height * size.height)
                let stops = Self.fading.map { Gradient.Stop(color: light.tone.color.opacity($0.part * strength), location: $0.at) }
                place.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                           with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: 1))
            }
        }
    }
}

// MARK: - Images

@MainActor
enum AppImages {
    private static var icons: [AppIcon: NSImage] = [:]

    /// The chosen icon of the app, as it stands in the Dock.
    static func icon(_ icon: AppIcon) -> NSImage {
        if let ready = icons[icon] { return ready }
        let image = Loc.resources.url(forResource: icon.fileName, withExtension: "png", subdirectory: "Icons").flatMap(NSImage.init(contentsOf:)) ?? NSImage()
        icons[icon] = image
        return image
    }

    /// Signs that Apple's symbols do not have: Bluetooth (Lucide), Telegram and Instagram (Simple Icons).
    static func sign(_ name: String) -> NSImage {
        if let ready = signs[name] { return ready }
        let image = Loc.resources.url(forResource: name, withExtension: "svg", subdirectory: "ThirdParty").flatMap(NSImage.init(contentsOf:)) ?? NSImage()
        image.isTemplate = true
        signs[name] = image
        return image
    }
    private static var signs: [String: NSImage] = [:]

    /// Nothing is open: the large pictures can be read again when they are needed.
    static func forget() { icons = [:] }

    /// The sign in the menu bar.
    static func menuBar(_ sign: MenuBarSign) -> NSImage {
        guard let symbol = sign.symbol else { return moon(height: 16) }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 14, weight: .medium)) ?? moon(height: 16)
        image.isTemplate = true
        return image
    }

    /// The cup in the menu bar, as large as the moon.
    static func cup(height: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: height, height: height), flipped: true) { area in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(CupShape().path(in: area).cgPath)
            context.setStrokeColor(.black)
            context.setLineWidth(CupShape.line * height)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The logo's sign, the moon with a line, as a monochrome template. Same geometry as the master SVG.
    static func moon(height: CGFloat) -> NSImage {
        // the sign's box in the SVG: x 266…758, y 268…794
        let scale = height / 526
        let image = NSImage(size: NSSize(width: (492 * scale).rounded(.up), height: height), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -266, y: -268)
            // two arcs through (329.3, 405) and (694.7, 405): radius 232 outside, 196 inside
            let half = (694.7 - 329.3) / 2, outer = 232.0, inner = 196.0
            let outerY = 405 + (outer * outer - half * half).squareRoot(), innerY = 405 + (inner * inner - half * half).squareRoot()
            let outerAngle = atan2(405 - outerY, half), innerAngle = atan2(405 - innerY, half)
            let moon = CGMutablePath()
            moon.addArc(center: CGPoint(x: 512, y: outerY), radius: outer, startAngle: outerAngle, endAngle: .pi - outerAngle, clockwise: false)
            moon.addArc(center: CGPoint(x: 512, y: innerY), radius: inner, startAngle: .pi - innerAngle, endAngle: innerAngle, clockwise: true)
            moon.closeSubpath()
            context.setFillColor(.black)
            context.setStrokeColor(.black)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.addPath(moon)
            context.setLineWidth(22)
            context.drawPath(using: .fillStroke)
            context.setLineWidth(58)
            context.move(to: CGPoint(x: 512, y: 300))
            context.addLine(to: CGPoint(x: 512, y: 520))
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }
}

extension AppIcon {
    var fileName: String {
        switch self {
        case .night: return "Night"
        case .dawn: return "Dawn"
        case .graphite: return "Graphite"
        case .aurora: return "Aurora"
        case .tale: return "Tale"
        }
    }

    var title: String {
        switch self {
        case .night: return L("Night")
        case .dawn: return L("Dawn")
        case .graphite: return L("Graphite")
        case .aurora: return L("Aurora")
        case .tale: return L("Fairy Tale")
        }
    }
}

/// The app icon without the empty margin around it, so that its visible square has the given side.
struct AppIconView: View {
    let icon: AppIcon
    let side: CGFloat

    var body: some View {
        let whole = side * 1024 / 824
        Image(nsImage: AppImages.icon(icon))
            .resizable()
            .interpolation(.high)
            .frame(width: whole, height: whole)
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

/// The sign of an action.
struct ActionSign: View {
    let action: NightAction
    var size: CGFloat = 16

    var body: some View {
        Group {
            switch action {
            case .pause: symbol("pause")
            case .mute: symbol("speaker.slash")
            case .quitApps: symbol("macwindow")
            case .bluetooth:
                Image(nsImage: AppImages.sign("bluetooth-off")).resizable().frame(width: size * 1.12, height: size * 1.12)
            case .wifi: symbol("wifi.slash")
            case .lock: symbol("lock")
            case .sleep: symbol("moon")
            }
        }
        .accessibilityHidden(true)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: size, weight: .medium))
    }
}

/// The sign of Caffeine: a cup with three lines of steam, in a square.
struct CupShape: Shape {
    /// The thickness of the lines, as a part of the side.
    static let line = 0.074

    func path(in area: CGRect) -> Path {
        let unit = area.width / 24
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: area.minX + x * unit, y: area.minY + y * unit) }
        return Path { path in
            path.move(to: point(1.2, 8.2))
            path.addLine(to: point(17.4, 8.2))
            path.addLine(to: point(17.4, 17.6))
            path.addArc(center: point(12.4, 17.6), radius: 5 * unit, startAngle: .zero, endAngle: .degrees(90), clockwise: false)
            path.addLine(to: point(6.2, 22.6))
            path.addArc(center: point(6.2, 17.6), radius: 5 * unit, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
            path.closeSubpath()
            path.move(to: point(17.4, 8.2))
            path.addLine(to: point(18.4, 8.2))
            path.addArc(center: point(18.4, 12.6), radius: 4.4 * unit, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            path.addLine(to: point(17.4, 17))
            for x in [4.9, 9.3, 13.7] {
                path.move(to: point(x, 1.4))
                path.addLine(to: point(x, 3.9))
            }
        }
    }
}

struct CupSign: View {
    var size: CGFloat = 16
    var body: some View {
        CupShape()
            .stroke(style: StrokeStyle(lineWidth: size * CupShape.line, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
