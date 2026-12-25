import SwiftUI

extension Color {
    init(_ rgb: RGB) { self.init(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b) }
}

/// A cover for songs whose player sends none. The same song always gets the same one.
struct CoverRecipe: Equatable, Sendable {
    var style: Int
    /// Background, bright (also the song's accent), light.
    var colors: [RGB]
    /// 0..<1, nudges the drawing so songs sharing a style still differ.
    var variation: Double

    init(title: String, artist: String) {
        let hash = Self.hash(title + "\u{1f}" + artist)
        style = Int(hash % 3)
        colors = Self.palettes[Int((hash >> 8) % UInt64(Self.palettes.count))]
        variation = Double((hash >> 24) % 1000) / 1000
    }

    /// FNV-1a. Swift's own hash changes on every launch.
    static func hash(_ text: String) -> UInt64 {
        text.utf8.reduce(0xcbf29ce484222325) { ($0 ^ UInt64($1)) &* 0x100000001b3 }
    }

    // Types are spelled out because older Swift versions give up on this as one expression.
    private static let paletteCodes: [[Int]] = [
        [0x103f4c, 0xff7350, 0xffe0b0], [0x43203a, 0xf6bd1b, 0xe2502b], [0x1d2f70, 0x7fdcc4, 0xf4efdc],
        [0x23391f, 0xc4e05a, 0xf6ead0], [0x4a1420, 0xff8fa0, 0xffd9b8], [0x2b2b33, 0x7db8ff, 0xf2f2ee],
        [0x5b2a12, 0xffa94a, 0xfbe9c9], [0x123b36, 0xf2a3c7, 0xe9f5d8],
    ]
    static let palettes: [[RGB]] = paletteCodes.map { $0.map(rgb) }

    private static func rgb(_ code: Int) -> RGB {
        let r = Double(code >> 16 & 255), g = Double(code >> 8 & 255), b = Double(code & 255)
        return RGB(r: r / 255, g: g / 255, b: b / 255)
    }
}

struct GeneratedCover: View {
    let recipe: CoverRecipe

    var body: some View {
        Canvas { context, size in
            let s = size.width, v = recipe.variation
            let bright = Color(recipe.colors[1]), light = Color(recipe.colors[2]), base = Color(recipe.colors[0])
            func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
                Path(ellipseIn: CGRect(x: (x - r) * s, y: (y - r) * s, width: 2 * r * s, height: 2 * r * s))
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            switch recipe.style {
            case 0: // sun over water
                context.fill(circle(0.3 + v * 0.4, 0.4, 0.2 + v * 0.06), with: .color(bright))
                for i in 0..<5 {
                    context.fill(Path(CGRect(x: 0, y: (0.62 + Double(i) * 0.08) * s, width: s, height: 0.03 * s)),
                                 with: .color(light.opacity(1 - Double(i) * 0.17)))
                }
            case 1: // nested suns
                var sky = context
                sky.clip(to: Path(CGRect(x: 0, y: 0, width: s, height: 0.74 * s)))
                for (radius, color) in [(0.48, light), (0.34, bright), (0.19, base)] {
                    sky.fill(circle(0.35 + v * 0.3, 0.74, radius), with: .color(color))
                }
                context.fill(Path(CGRect(x: 0, y: 0.78 * s, width: s, height: 0.05 * s)), with: .color(bright))
            default: // orbits
                context.translateBy(x: s / 2, y: s / 2)
                context.rotate(by: .degrees(-60 + v * 120))
                for (i, r) in [0.19, 0.33, 0.46].enumerated() {
                    let ring = Path(ellipseIn: CGRect(x: -r * s, y: -r * 0.55 * s, width: 2 * r * s, height: 1.1 * r * s))
                    context.stroke(ring, with: .color(bright.opacity(1 - Double(i) * 0.25)), lineWidth: 0.045 * s)
                }
                context.fill(Path(ellipseIn: CGRect(x: -0.1 * s, y: -0.1 * s, width: 0.2 * s, height: 0.2 * s)), with: .color(light))
            }
        }
    }
}
