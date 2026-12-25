import SwiftUI

/// How the clarity setting turns into glass.
enum GlassLook {
    /// Black laid evenly in the glass. Some always stays, or white text is lost over a white page.
    static func shade(clarity: Double) -> Double { 0.6 - 0.3 * clarity }
    /// How much of the milky, blurring glass covers the clear one.
    static func frost(clarity: Double) -> Double { max(0, 1 - clarity * 1.6) }
    /// The clearer the glass, the more the text has to stand out by itself.
    static func textShadow(clarity: Double) -> Double { 0.3 + 0.4 * clarity }
}

/// Apple's Liquid Glass, which bends what is behind it at the edges.
struct GlassCard<Outline: Shape>: View {
    let clarity: Double
    let shape: Outline

    var body: some View {
        ZStack {
            Color.clear.glassEffect(.clear, in: shape)
            if GlassLook.frost(clarity: clarity) > 0 {
                Color.clear.glassEffect(.regular, in: shape).opacity(GlassLook.frost(clarity: clarity))
            }
            shape.fill(.black.opacity(GlassLook.shade(clarity: clarity)))
        }
    }
}
