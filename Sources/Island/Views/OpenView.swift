import SwiftUI

struct OpenView: View {
    let model: IslandModel
    let topInset: CGFloat
    var isGlass = false

    var body: some View {
        Group {
            if let song = model.music.current {
                player(song)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.slash").font(.system(size: 26))
                    Text("Nothing playing").font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white.opacity(isGlass ? 0.95 : 0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottomTrailing) { settingsButton }
            }
        }
        .padding(.top, topInset + 6)
        .padding(.horizontal, 22)
        .padding(.bottom, 11)
    }

    private func player(_ song: NowPlaying) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: 14) {
                Button { model.openPlayer() } label: {
                    CoverView(model: model, size: 72, radius: 14)
                        .scaleEffect(song.isPlaying ? 1 : 0.92)
                        .animation(.spring(response: 0.4, dampingFraction: 0.65), value: song.isPlaying)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open the player")
                VStack(alignment: .leading, spacing: 0) {
                    Text(song.displayTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                    Text(song.displayArtist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(isGlass ? 0.92 : 0.6))
                        .padding(.top, 2)
                    Spacer(minLength: 0)
                    HStack(spacing: 10) {
                        control("backward.fill", 15, "Previous song", .previous, song)
                        control(song.isPlaying ? "pause.fill" : "play.fill", 22, song.isPlaying ? "Pause" : "Play", .toggle, song)
                        control("forward.fill", 15, "Next song", .next, song)
                        Spacer(minLength: 0)
                        settingsButton
                    }
                    .padding(.leading, -8) // lines the first arrow up with the text
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 72)
            }
            if let duration = song.duration {
                ProgressRow(song: song, duration: duration, isGlass: isGlass) { model.music.seek(to: $0) }
                    .id(song.trackID) // a drag must not end up seeking in the next song
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    private var settingsButton: some View {
        Button { model.openSettings() } label: {
            Image(systemName: "gearshape.fill").font(.system(size: 13)).opacity(isGlass ? 0.9 : 0.5)
        }
        .buttonStyle(ControlStyle())
        .accessibilityLabel("Settings")
    }

    private func control(_ symbol: String, _ size: CGFloat, _ label: String, _ command: MediaCommand, _ song: NowPlaying) -> some View {
        Button { model.music.send(command) } label: {
            Image(systemName: symbol).font(.system(size: size)).contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(ControlStyle())
        .disabled(!song.allows(command))
        .accessibilityLabel(label)
    }
}

private struct ControlStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.3))
            .frame(width: 34, height: 34)
            .background(Circle().fill(.white.opacity(hovering && isEnabled ? 0.13 : 0)))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

private struct ProgressRow: View {
    let song: NowPlaying
    let duration: Double
    let isGlass: Bool
    let seek: (Double) -> Void
    @State private var dragged: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let position = dragged.map { $0 * duration } ?? song.position(at: context.date)
            HStack(spacing: 10) {
                Text(Self.clock(position))
                bar(fraction: position / duration)
                Text(Self.clock(duration))
            }
            .font(.system(size: 10, weight: .medium).monospacedDigit())
            .foregroundStyle(.white.opacity(isGlass ? 0.92 : 0.5))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Song position")
            .accessibilityValue("\(Self.clock(position)) of \(Self.clock(duration))")
        }
    }

    private func bar(fraction: Double) -> some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(isGlass ? 0.35 : 0.2))
                Capsule().fill(.white).frame(width: max(0, min(1, fraction)) * space.size.width)
            }
            .opacity(song.allows(.seek) ? 1 : 0.5)
            .frame(height: dragged == nil ? 4 : 7)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { dragged = max(0, min(1, $0.location.x / space.size.width)) }
                .onEnded { _ in
                    if let dragged { seek(dragged * duration) }
                    dragged = nil
                }, isEnabled: song.allows(.seek))
        }
        .frame(height: 16)
        .animation(.easeOut(duration: 0.15), value: dragged == nil)
    }

    static func clock(_ seconds: Double) -> String {
        let total = Int(max(0, min(seconds, 359_999))), hours = total / 3600
        let rest = String(format: hours > 0 ? "%02d:%02d" : "%d:%02d", total / 60 % 60, total % 60)
        return hours > 0 ? "\(hours):\(rest)" : rest
    }
}
