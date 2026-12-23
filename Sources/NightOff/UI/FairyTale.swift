// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import SwiftUI

/// The landscape of the "Fairy Tale" theme along the lower edge of a window: a forest in the mist, a castle behind it
/// and fireflies. It is the same every time and nothing in it moves.
struct FairyTale: View {
    /// How bright the mist and the fireflies are.
    let strength: Double
    @Environment(\.layoutDirection) private var direction

    static let far = Tone(0x54236A), middle = Tone(0x3C1657), near = Tone(0x220B3C)
    static let wall = Tone(0x5F2C74), roof = Tone(0x431B5B), window = Tone(0xFFE0B0)
    static let mist = Tone(0xFFB4EC, 0.06), fire = Tone(0xFFD3A0)
    /// What a text may lie on. The tests work out the contrast.
    static let surfaces = [far, middle, near, wall, roof]

    var body: some View {
        Canvas { context, size in
            // The main window and the panel are covered with cards down to the lower edge: there the forest is lower,
            // the castle is out of sight and the fireflies keep to the edges, so that nothing glows behind a text.
            // In the settings the castle stands where there is nothing to read: under the menu.
            let isPicture = size.height < 120, isNarrow = !isPicture && size.width < 520
            // One unit is a point of the drawing the theme was designed in, where the tallest tree is 215 high.
            let unit = (isPicture ? size.height * 0.62 : isNarrow ? min(size.height * 0.17, 112) : min(size.height * 0.24, 165)) / 215
            let scene = Scene(width: size.width / unit, castle: isNarrow ? nil : (isPicture ? size.width - 142 * unit : direction == .leftToRight ? 103 : size.width - 103) / unit,
                              edge: isPicture ? nil : (isNarrow ? 15 : 196) / unit, isTurned: direction == .rightToLeft)
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: unit, y: unit)
            context.fill(scene.ridge(seed: 5, height: 118, wave: 10, trees: 80...138, step: 46, clearing: 128), with: .color(Self.far.color))
            if let place = scene.castle { castle(context, at: CGPoint(x: place, y: -178)) }
            veil(context, scene.width * 0.4, -96, scene.width * 0.55)
            context.fill(scene.ridge(seed: 11, height: 54, wave: 12, trees: 110...215, step: 70, clearing: 74), with: .color(Self.middle.color))
            veil(context, scene.width * 0.7, -34, scene.width * 0.5)
            context.fill(scene.ridge(seed: 2, height: -12, wave: 8, trees: 120...188, step: 88, clearing: 0), with: .color(Self.near.color))
            for fly in scene.fireflies { glow(context, fly.place, fly.size) }
        }
        .overlay(Sparkles())
    }

    private func castle(_ context: GraphicsContext, at place: CGPoint) {
        var castle = context
        castle.translateBy(x: place.x, y: place.y)
        castle.fill(Path { path in
            path.move(to: CGPoint(x: -170, y: 80))
            path.addCurve(to: CGPoint(x: 0, y: -5), control1: CGPoint(x: -110, y: 20), control2: CGPoint(x: -70, y: -4))
            path.addCurve(to: CGPoint(x: 170, y: 80), control1: CGPoint(x: 70, y: -4), control2: CGPoint(x: 110, y: 20))
            path.closeSubpath()
        }, with: .color(Self.far.color))
        castle.scaleBy(x: 1.42, y: 1.42)
        // The middle of each tower, its width and height, and the height of its roof.
        let towers: [(x: CGFloat, width: CGFloat, height: CGFloat, roof: CGFloat)] = [(-46, 10, 30, 26), (-27, 14, 56, 38), (27, 13, 66, 38), (47, 10, 34, 26), (0, 20, 92, 54)]
        castle.fill(Path { path in
            path.addRect(CGRect(x: -48, y: -20, width: 96, height: 22))
            for tower in towers { path.addRect(CGRect(x: tower.x - tower.width / 2, y: -tower.height, width: tower.width, height: tower.height + 2)) }
        }, with: .color(Self.wall.color))
        castle.fill(Path { path in
            for tower in towers {
                path.move(to: CGPoint(x: tower.x - tower.width * 0.74, y: -tower.height))
                path.addLine(to: CGPoint(x: tower.x, y: -tower.height - tower.roof))
                path.addLine(to: CGPoint(x: tower.x + tower.width * 0.74, y: -tower.height))
                path.closeSubpath()
            }
        }, with: .color(Self.roof.color))
        let windows: [CGPoint] = [CGPoint(x: 0, y: -80), CGPoint(x: -5, y: -60), CGPoint(x: 5, y: -42), CGPoint(x: -27, y: -44), CGPoint(x: 27, y: -54), CGPoint(x: -14, y: -12), CGPoint(x: 14, y: -12)]
        castle.fill(Path { path in
            for window in windows { path.addRoundedRect(in: CGRect(x: window.x - 1.8, y: window.y, width: 3.6, height: 7), cornerSize: CGSize(width: 1.8, height: 1.8)) }
        }, with: .color(Self.window.color.opacity(0.85)))
    }

    /// A stripe of mist between two rows of trees.
    private func veil(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
        guard strength > 0 else { return }
        var place = context
        place.translateBy(x: x, y: y)
        place.scaleBy(x: width, y: 58)
        let stops = NorthernLights.fading.map { Gradient.Stop(color: Self.mist.color.opacity($0.part * strength), location: $0.at) }
        place.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: 1))
    }

    private func glow(_ context: GraphicsContext, _ place: CGPoint, _ size: CGFloat) {
        guard strength > 0 else { return }
        let round = CGRect(x: place.x - size * 3.6, y: place.y - size * 3.6, width: size * 7.2, height: size * 7.2)
        context.fill(Path(ellipseIn: round), with: .radialGradient(Gradient(colors: [Self.fire.color.opacity(0.6 * strength), Self.fire.color.opacity(0.18 * strength), Self.fire.color.opacity(0)]),
                                                                   center: place, startRadius: 0, endRadius: size * 3.6))
        context.fill(Path(ellipseIn: CGRect(x: place.x - size * 0.7, y: place.y - size * 0.7, width: size * 1.4, height: size * 1.4)), with: .color(Tone(0xFFF4DD).color.opacity(0.9)))
    }

    /// Where everything stands. The numbers only look random.
    private struct Scene {
        let width: CGFloat
        /// Its middle.
        let castle: CGFloat?
        /// How far from the edge the fireflies may fly; nil: everywhere.
        let edge: CGFloat?
        /// The menu of the settings is on the right side.
        let isTurned: Bool

        /// The ground with trees on it. "clearing": no tree stands nearer to the castle than this.
        func ridge(seed: Double, height: CGFloat, wave: CGFloat, trees: ClosedRange<CGFloat>, step: CGFloat, clearing: CGFloat) -> Path {
            var random = Chance(seed)
            func ground(_ x: CGFloat) -> CGFloat { -height + wave * sin(x / 170 + seed) + wave * 0.5 * sin(x / 71 + 2 * seed) }
            return Path { path in
                path.move(to: CGPoint(x: 0, y: 40))
                for x in stride(from: 0, through: width + 20, by: 20) { path.addLine(to: CGPoint(x: x, y: ground(x))) }
                path.addLine(to: CGPoint(x: width + 20, y: 40))
                path.closeSubpath()
                var x = -step * 0.3
                while x < width + step {
                    let tall = random.next(trees), wide = tall * random.next(0.44...0.52), tiers = random.next(0...1) < 0.5 ? 4 : 5
                    if castle.map({ abs(x - $0) >= clearing }) ?? true { fir(&path, x: x, base: ground(x) + 34, height: tall + 22, width: wide, tiers: tiers) }
                    x += step * random.next(0.7...1.3)
                }
            }
        }

        /// A fir tree of four or five tiers.
        private func fir(_ path: inout Path, x: CGFloat, base: CGFloat, height: CGFloat, width: CGFloat, tiers: Int) {
            var side: [CGPoint] = []
            for tier in 1...tiers {
                let part = CGFloat(tier) / CGFloat(tiers), y = base - height + height * 0.94 * part, reach = width / 2 * (0.26 + 0.74 * part)
                side.append(CGPoint(x: reach, y: y))
                if tier < tiers { side.append(CGPoint(x: reach * 0.5, y: y - height * 0.022)) }
            }
            path.move(to: CGPoint(x: x, y: base - height))
            for point in side { path.addLine(to: CGPoint(x: x + point.x, y: point.y)) }
            for point in side.reversed() { path.addLine(to: CGPoint(x: x - point.x, y: point.y)) }
            path.closeSubpath()
        }

        var fireflies: [(place: CGPoint, size: CGFloat)] {
            var random = Chance(7)
            let count = edge == nil ? 5 : 7
            return (0..<count).map { index in
                let part = (CGFloat(index) + random.next(0.15...0.85)) / CGFloat(count), size = random.next(3.2...6)
                // One after another from the ground upwards. Every third one is on the side where there is less room.
                guard let edge else { return (CGPoint(x: part * width, y: -random.next(66...250)), size) }
                let side = index % 3 == 1 ? random.next(6...min(edge, 34)) : random.next(6...edge)
                return (CGPoint(x: (index % 3 == 1) != isTurned ? width - side : side, y: -52 - part * 250), size)
            }
        }
    }

    /// The same numbers in the same order every time.
    private struct Chance {
        private var state: UInt64
        init(_ seed: Double) { state = UInt64(seed * 7919) + 104_729 }

        mutating func next(_ range: ClosedRange<CGFloat>) -> CGFloat {
            state = (state &* 6_364_136_223_846_793_005) &+ 1_442_695_040_888_963_407
            return range.lowerBound + CGFloat(state >> 40) / CGFloat(1 << 24) * (range.upperBound - range.lowerBound)
        }
    }

    /// Stars with four rays.
    private struct Sparkles: View {
        /// Place in the window, reach in points, brightness.
        private static let all: [(x: Double, y: Double, reach: Double, light: Double)] = [
            (0.955, 0.205, 6.5, 0.85), (0.64, 0.036, 6, 0.8), (0.026, 0.30, 4.5, 0.6), (0.79, 0.022, 3.5, 0.55), (0.44, 0.055, 3.5, 0.45),
        ]

        var body: some View {
            Canvas { context, size in
                let scale = min(1, size.height / 300)
                for star in Self.all {
                    var place = context
                    place.translateBy(x: star.x * size.width, y: star.y * size.height)
                    place.scaleBy(x: star.reach * scale, y: star.reach * scale)
                    place.fill(Self.star, with: .color(.white.opacity(star.light)))
                }
            }
        }

        private static let star = Path { path in
            path.move(to: CGPoint(x: 0, y: -1))
            for turn in 0..<4 {
                let angle = Double(turn) * .pi / 2
                func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * cos(angle) - y * sin(angle), y: x * sin(angle) + y * cos(angle)) }
                path.addCurve(to: point(1, 0), control1: point(0.08, -0.18), control2: point(0.18, -0.08))
            }
        }
    }
}
