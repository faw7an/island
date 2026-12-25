import SwiftUI

struct IslandView: View {
    let model: IslandModel
    /// Shows one state whatever the music is doing, for the preview in Settings.
    var forced: Presentation?

    var body: some View {
        if let geometry = model.geometry {
            let shown = forced ?? model.presentation
            let floats = shown == .open && geometry.floats
            // A card leaves the notch as it is and opens below it.
            let presentation = floats ? .notch : shown
            let size = geometry.size(for: presentation)
            let isOpen = presentation == .open, isPlain = presentation == .notch || presentation == .hidden
            let isGlass = isOpen && model.isGlass
            // Glass bends light oddly in the thin outward curves, so it goes without them.
            let shape = IslandShape(flare: isPlain || isGlass ? 0 : 10, radius: isOpen ? 30 : 12)

            ZStack(alignment: .top) {
                if isOpen {
                    openView(topInset: geometry.notch.height)
                        .frame(width: size.width, height: size.height)
                        .background(alignment: .topLeading) { glow }
                    .transition(.blurReplace)
                } else if !isPlain {
                    ClosedView(model: model, notchWidth: geometry.notch.width)
                        .frame(width: size.width, height: size.height)
                        .transition(.blurReplace)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipShape(shape)
            .background {
                if isGlass {
                    GlassCard(clarity: model.settings.clarity, shape: shape).transition(.opacity)
                } else {
                    shape.fill(.black).shadow(color: .black.opacity(isOpen ? 0.4 : 0), radius: 18, y: 8).transition(.opacity)
                }
            }
            .opacity(presentation == .hidden ? 0 : 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .top) {
                if floats {
                    card.offset(y: geometry.notch.height + NotchGeometry.gap)
                        .transition(.scale(scale: 0.7, anchor: .top).combined(with: .opacity))
                }
            }
            .environment(\.colorScheme, .dark)
            // The island never has focus, and macOS turns glass dull and milky without it.
            .environment(\.appearsActive, true)
        }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return openView(topInset: 8)
            .frame(width: 360, height: NotchGeometry.cardHeight)
            .background(alignment: .topLeading) { glow }
            .clipShape(shape)
            .background {
                if model.isGlass {
                    GlassCard(clarity: model.settings.clarity, shape: shape)
                } else {
                    shape.fill(.black).shadow(color: .black.opacity(0.4), radius: 18, y: 8)
                }
            }
    }

    private func openView(topInset: CGFloat) -> some View {
        let shadow = Color.black.opacity(model.isGlass ? GlassLook.textShadow(clarity: model.settings.clarity) : 0)
        return OpenView(model: model, topInset: topInset, isGlass: model.isGlass)
            // A tight one to outline the letters and a wide one to calm the page behind them.
            .shadow(color: shadow, radius: 1)
            .shadow(color: shadow, radius: 7)
    }

    @ViewBuilder private var glow: some View {
        if model.music.current != nil, model.settings.showsGlow, !model.isGlass {
            Ellipse()
                .fill(EllipticalGradient(colors: [Color(model.accent), .clear], endRadiusFraction: 0.5))
                .frame(width: 270, height: 210)
                .opacity(0.36)
                .offset(x: -44, y: 8)
                .allowsHitTesting(false)
        }
    }
}
