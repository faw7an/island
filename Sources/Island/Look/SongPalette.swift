import CoreGraphics
import Foundation
import ImageIO

struct RGB: Equatable, Hashable, Sendable {
    var r, g, b: Double

    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// Mixed towards white until it reads clearly on black (contrast of at least 4.5).
    var readableOnBlack: RGB {
        var color = self
        while (color.luminance + 0.05) / 0.05 < 4.6 {
            color = RGB(r: color.r + (1 - color.r) * 0.08, g: color.g + (1 - color.g) * 0.08, b: color.b + (1 - color.b) * 0.08)
        }
        return color
    }
}

enum CoverPicture {
    /// Decoded no larger than the island ever shows it, 72 pt on a Retina screen, with room for wide pictures.
    static func small(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 360,
        ] as CFDictionary)
    }
}

enum SongPalette {
    static let neutral = RGB(r: 0.86, g: 0.86, b: 0.84)

    /// The most vivid colour family in a cover, made readable on black.
    static func accent(from image: CGImage) -> RGB {
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return neutral }

        // Twelve hue families, each weighted by how vivid its pixels are.
        var families = [(weight: Double, r: Double, g: Double, b: Double)](repeating: (0, 0, 0, 0), count: 12)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255, g = Double(pixels[i + 1]) / 255, b = Double(pixels[i + 2]) / 255
            let high = max(r, g, b), low = min(r, g, b), spread = high - low
            guard high > 0.08, spread > 0.04 else { continue }
            let hue = high == r ? (g - b) / spread : high == g ? 2 + (b - r) / spread : 4 + (r - g) / spread
            let family = Int(((hue / 6 + 1).truncatingRemainder(dividingBy: 1) * 12).rounded()) % 12
            let weight = spread * spread / high
            families[family].weight += weight
            families[family].r += r * weight
            families[family].g += g * weight
            families[family].b += b * weight
        }
        guard let best = families.max(by: { $0.weight < $1.weight }),
              best.weight > Double(side * side) * 0.002 else { return neutral }
        return RGB(r: best.r / best.weight, g: best.g / best.weight, b: best.b / best.weight).readableOnBlack
    }
}
