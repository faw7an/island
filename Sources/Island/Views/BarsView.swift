import SwiftUI

/// Four bars, each 0...1. At zero they rest as dots.
struct BarsView: View {
    let levels: [Double]
    let color: Color

    var body: some View {
        BarsShape(levels: levels).fill(color).frame(width: 17.5, height: 18)
    }
}

/// One path for all bars, so each frame is a redraw and never a new layout.
private struct BarsShape: Shape {
    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>>

    init(levels: [Double]) {
        let l = levels + Array(repeating: 0, count: max(0, 4 - levels.count))
        animatableData = AnimatablePair(AnimatablePair(l[0], l[1]), AnimatablePair(l[2], l[3]))
    }

    func path(in rect: CGRect) -> Path {
        let levels = [animatableData.first.first, animatableData.first.second,
                      animatableData.second.first, animatableData.second.second]
        var path = Path()
        for (i, level) in levels.enumerated() {
            let height = 2.5 + (rect.height - 2.5) * max(0, min(1, level))
            path.addRoundedRect(in: CGRect(x: Double(i) * 5, y: rect.midY - height / 2, width: 2.5, height: height),
                                cornerSize: CGSize(width: 1.25, height: 1.25))
        }
        return path
    }
}

/// Bars that follow the real sound, or a made-up rhythm when there is none to follow.
struct MusicBars: View {
    let model: IslandModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let playing = model.music.current?.isPlaying ?? false
        Group {
            if !playing {
                BarsView(levels: [0, 0, 0, 0], color: model.barColor)
            } else if reduceMotion {
                BarsView(levels: [0.45, 0.8, 0.6, 0.35], color: model.barColor)
            } else if let levels = model.sound.levels {
                BarsView(levels: levels, color: model.barColor)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 24)) { context in
                    BarsView(levels: Self.rhythm(at: context.date.timeIntervalSinceReferenceDate), color: model.barColor)
                }
            }
        }
        .animation(.easeOut(duration: 0.35), value: playing)
        .accessibilityHidden(true)
    }

    static func rhythm(at time: Double) -> [Double] {
        (0..<4).map { i in
            let offset = Double(i)
            let beat = pow(1 - (time * 1.87 + offset * 0.09).truncatingRemainder(dividingBy: 1), 2.2)
            return min(1, 0.12 + 0.5 * beat + 0.38 * abs(sin(time * (3.1 + offset * 0.9) + offset * 1.7)))
        }
    }
}
