import Foundation
import Testing
@testable import Island

@MainActor
struct RhythmTests {
    private let frames = (0..<2400).map { MusicBars.rhythm(at: 820_000_000 + Double($0) / 24) } // 100 s on screen

    /// How closely two bars move together, from -1 to 1.
    private func likeness(_ a: [Double], _ b: [Double]) -> Double {
        let n = Double(a.count), meanA = a.reduce(0, +) / n, meanB = b.reduce(0, +) / n
        let both = zip(a, b).reduce(0) { $0 + ($1.0 - meanA) * ($1.1 - meanB) }
        let spreadA = a.reduce(0) { $0 + pow($1 - meanA, 2) }, spreadB = b.reduce(0) { $0 + pow($1 - meanB, 2) }
        return both / (spreadA * spreadB).squareRoot()
    }

    @Test func noBarCopiesAnotherSoNoWaveTravelsAcross() {
        let bars = (0..<4).map { i in frames.map { $0[i] } }
        for i in 0..<4 {
            for j in 0..<4 where i != j {
                for lag in 0...8 { // a copy up to a third of a second late
                    #expect(abs(likeness(Array(bars[i].dropLast(lag)), Array(bars[j].dropFirst(lag)))) < 0.3)
                }
            }
        }
    }

    @Test func staysInRangeAndKeepsMovingWithoutJumping() {
        #expect(frames.allSatisfy { $0.count == 4 && $0.allSatisfy { (0...1).contains($0) } })
        for i in 0..<4 {
            let steps = zip(frames, frames.dropFirst()).map { abs($1[i] - $0[i]) }
            #expect(steps.max()! < 0.35)
            #expect(steps.reduce(0, +) / Double(steps.count) > 0.04)
        }
    }
}
