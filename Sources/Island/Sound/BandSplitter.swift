import Accelerate

/// Turns sound into four bar heights, bass to treble. Rises at once and falls gently.
struct BandSplitter {
    private static let size = 1024
    private static let bands: [(low: Double, high: Double, gain: Float)] = [
        (40, 150, 1), (150, 600, 1.3), (600, 2500, 2), (2500, 10000, 3),
    ]

    private let sampleRate: Double
    private let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: size, isHalfWindow: false)
    private let transform = try? vDSP.DiscreteFourierTransform(
        count: size, direction: .forward, transformType: .complexComplex, ofType: Float.self)
    private let zeros = [Float](repeating: 0, count: size)
    private var history = [Float](repeating: 0, count: size)
    private var held = [Double](repeating: 0, count: 4)

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    mutating func levels(for samples: [Float]) -> [Double] {
        history = Array((history + samples).suffix(Self.size))
        guard let transform else { return held }
        let spectrum = transform.transform(real: vDSP.multiply(history, window), imaginary: zeros)
        let binWidth = sampleRate / Double(Self.size)
        for (i, band) in Self.bands.enumerated() {
            let first = max(1, Int((band.low / binWidth).rounded()))
            let last = max(first, min(Self.size / 2 - 1, Int((band.high / binWidth).rounded(.down))))
            var power: Float = 0
            for bin in first...last {
                power += spectrum.real[bin] * spectrum.real[bin] + spectrum.imaginary[bin] * spectrum.imaginary[bin]
            }
            // A full-scale tone comes out near 1.
            let amplitude = power.squareRoot() / (Float(Self.size) / 4) * band.gain
            let decibels = 20 * log10(Double(max(amplitude, 1e-7)))
            held[i] = max(min(1, max(0, (decibels + 42) / 42)), held[i] * 0.84)
        }
        return held
    }
}
