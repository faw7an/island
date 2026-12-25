import CoreGraphics
import Testing
@testable import Island

struct LookTests {
    /// An image whose first `share` of columns is `main` and the rest `other`.
    private func image(_ main: RGB, _ other: RGB, share: Double) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for (color, rect) in [(other, CGRect(x: 0, y: 0, width: 100, height: 100)),
                              (main, CGRect(x: 0, y: 0, width: 100 * share, height: 100))] {
            context.setFillColor(CGColor(srgbRed: color.r, green: color.g, blue: color.b, alpha: 1))
            context.fill(rect)
        }
        return try #require(context.makeImage())
    }

    @Test(arguments: [RGB(r: 0, g: 0, b: 0), RGB(r: 0, g: 0, b: 0.3), RGB(r: 0.2, g: 0, b: 0)])
    func darkCoverIsReadable(color: RGB) throws {
        let accent = SongPalette.accent(from: try image(color, color, share: 1))
        #expect((accent.luminance + 0.05) / 0.05 >= 4.5)
    }

    @Test func vividWins() throws {
        let grey = RGB(r: 0.5, g: 0.5, b: 0.5), orange = RGB(r: 1, g: 0.5, b: 0.1)
        let accent = SongPalette.accent(from: try image(grey, orange, share: 0.8))
        #expect(accent.r > accent.g && accent.g > accent.b)
        #expect(accent.r - accent.b > 0.5)
    }

    @Test func sameSongSameCover() {
        #expect(CoverRecipe(title: "A", artist: "B") == CoverRecipe(title: "A", artist: "B"))
        // Pinned, so a randomly seeded hash can never sneak in.
        #expect(CoverRecipe.hash("a") == 0xaf63dc4c8601ec8c)
        let covers = (0..<40).map { CoverRecipe(title: "Song \($0)", artist: "B") }
        #expect(Set(covers.map(\.style)) == [0, 1, 2])
    }

    @Test func emptyTitleWorks() {
        #expect(CoverRecipe(title: "", artist: "").colors.count == 3)
    }

    @Test func everyPaletteIsReadable() {
        for colors in CoverRecipe.palettes {
            #expect((colors[1].luminance + 0.05) / 0.05 >= 4.5)
        }
    }
}
