import SwiftUI

struct CoverView: View {
    let model: IslandModel
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        Group {
            if let cover = model.cover {
                Image(nsImage: cover).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
            } else {
                GeneratedCover(recipe: model.recipe)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Beside the notch: cover and bars, plus the title for a moment when the song changes.
struct ClosedView: View {
    let model: IslandModel
    let notchWidth: CGFloat

    var body: some View {
        let peeking = model.presentation == .peek
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                CoverView(model: model, size: 22, radius: 6)
                if peeking {
                    Text(model.music.current?.displayTitle ?? "").fontWeight(.semibold).transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: notchWidth) // the camera is here
            HStack(spacing: 8) {
                if peeking {
                    Text(model.music.current?.displayArtist ?? "").foregroundStyle(.white.opacity(0.65)).transition(.opacity)
                }
                MusicBars(model: model)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .padding(.horizontal, 11)
    }
}
