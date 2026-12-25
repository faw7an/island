import AppKit
import SwiftUI

/// Bars that follow the real sound, or a made-up rhythm when there is none to follow.
struct MusicBars: View {
    let model: IslandModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let playing = model.music.current?.isPlaying ?? false
        BarsView(motion: !playing ? .resting : reduceMotion ? .still : .moving, color: NSColor(model.barColor)) { [sound = model.sound] in
            sound.levels ?? Self.rhythm(at: Date.now.timeIntervalSinceReferenceDate)
        }
        .frame(width: 17.5, height: 18)
        .accessibilityHidden(true)
    }

    /// Each bar drifts between random heights at its own speed. Sharing one beat looked like a wave crossing them.
    static func rhythm(at time: Double) -> [Double] {
        [3.9, 4.7, 4.3, 5.1].enumerated().map { bar, speed in // changes a second
            let moment = time * speed, step = moment.rounded(.down), part = moment - step
            let from = height(bar, Int(step)), to = height(bar, Int(step) + 1)
            return from + (to - from) * part * part * (3 - 2 * part)
        }
    }

    /// Looks random but depends only on its inputs (SplitMix64).
    private static func height(_ bar: Int, _ step: Int) -> Double {
        var x = UInt64(bitPattern: Int64(step &* 4 &+ bar)) &+ 0x9e3779b97f4a7c15
        x = (x ^ (x >> 30)) &* 0xbf58476d1ce4e5b9
        x = (x ^ (x >> 27)) &* 0x94d049bb133111eb
        return 0.1 + 0.9 * Double((x ^ (x >> 31)) % 1000) / 999
    }
}

/// Plain layers rather than SwiftUI: redrawing the bars through SwiftUI many times a second was
/// nearly all of the app's work while music played.
private struct BarsView: NSViewRepresentable {
    let motion: BarsLayerView.Motion
    let color: NSColor
    let levels: () -> [Double]

    func makeNSView(context: Context) -> BarsLayerView { BarsLayerView() }

    func updateNSView(_ view: BarsLayerView, context: Context) {
        view.levels = levels
        view.color = color
        view.motion = motion
    }
}

/// Four bars, each 0...1. At zero they rest as dots.
final class BarsLayerView: NSView {
    enum Motion { case resting, still, moving }

    var levels: () -> [Double] = { [] }
    var color = NSColor.white { didSet { if color != oldValue { paint(over: 0.5) } } }
    var motion = Motion.resting { didSet { if motion != oldValue { motionChanged() } } }

    private let bars = (0..<4).map { _ in CALayer() }
    private var shown = [0.0, 0, 0, 0]
    private var timer: Timer?

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 17.5, height: 18))
        wantsLayer = true
        for bar in bars {
            bar.cornerRadius = 1.25
            layer?.addSublayer(bar)
        }
        place(over: 0)
        paint(over: 0)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    /// The timer runs only while the bars are in a window, so nothing ticks behind a closed island.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        motionChanged()
    }

    override func layout() {
        super.layout()
        place(over: 0)
    }

    private func motionChanged() {
        timer?.invalidate()
        timer = nil
        switch motion {
        case .resting: show([0, 0, 0, 0], over: 0.35)
        case .still: show([0.45, 0.8, 0.6, 0.35], over: 0.35)
        case .moving:
            guard window != nil else { return }
            let timer = Timer(timeInterval: 1 / 24, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.show(self.levels(), over: 0)
                }
            }
            timer.tolerance = 0.005
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    private func show(_ levels: [Double], over duration: Double) {
        // Changes too small to see are not worth a frame.
        guard levels.count == 4, zip(levels, shown).contains(where: { abs($0 - $1) > 0.01 }) else { return }
        shown = levels
        place(over: duration)
    }

    private func place(over duration: Double) {
        animate(over: duration) {
            for (i, bar) in bars.enumerated() {
                let height = 2.5 + (bounds.height - 2.5) * max(0, min(1, shown[i]))
                bar.frame = CGRect(x: Double(i) * 5, y: bounds.midY - height / 2, width: 2.5, height: height)
            }
        }
    }

    private func paint(over duration: Double) {
        animate(over: duration) { for bar in bars { bar.backgroundColor = color.cgColor } }
    }

    private func animate(over duration: Double, _ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(duration == 0)
        CATransaction.setAnimationDuration(duration)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        change()
        CATransaction.commit()
    }
}
