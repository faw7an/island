import Foundation
import Testing
@testable import Island

struct BandSplitterTests {
    private func sine(_ hertz: Double, rate: Double) -> [Float] {
        (0..<1024).map { Float(0.5 * sin(2 * .pi * hertz * Double($0) / rate)) }
    }

    @Test func silenceIsFlat() {
        var splitter = BandSplitter(sampleRate: 48000)
        let levels = splitter.levels(for: [Float](repeating: 0, count: 1024))
        #expect(levels.count == 4)
        #expect(levels.allSatisfy { $0 < 0.05 })
    }

    @Test(arguments: [44100.0, 48000.0], [(80.0, 0), (300.0, 1), (1200.0, 2), (5000.0, 3)])
    func toneLightsItsBand(rate: Double, tone: (Double, Int)) throws {
        var splitter = BandSplitter(sampleRate: rate)
        let levels = splitter.levels(for: sine(tone.0, rate: rate))
        #expect(levels.firstIndex(of: try #require(levels.max())) == tone.1)
        #expect(levels[tone.1] > 0.5)
    }

    @Test func loudNoiseStaysInRange() {
        var splitter = BandSplitter(sampleRate: 48000)
        let levels = splitter.levels(for: (0..<4096).map { _ in Bool.random() ? 1 : -1 })
        #expect(levels.allSatisfy { (0...1).contains($0) })
    }

    @Test func fallsSlowly() {
        var splitter = BandSplitter(sampleRate: 48000)
        let loud = splitter.levels(for: sine(80, rate: 48000))[0]
        let after = splitter.levels(for: [Float](repeating: 0, count: 1024))[0]
        #expect(after < loud && after > loud * 0.5)
    }
}
