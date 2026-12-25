import AppKit
import Observation
import SwiftUI

/// Joins the music, the sound and the pointer into what the views show.
@MainActor @Observable
final class IslandModel {
    let music: MusicSource
    let sound: SystemAudioTap
    let settings: IslandSettings
    private(set) var isGlass = false
    private(set) var presentation = Presentation.hidden
    private(set) var geometry: NotchGeometry?
    private(set) var cover: NSImage?
    private(set) var recipe = CoverRecipe(title: "", artist: "")
    private(set) var accent = SongPalette.neutral

    @ObservationIgnored private var state = IslandState()
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var hoverTask: Task<Void, Never>?
    @ObservationIgnored private var hoverTarget = false
    @ObservationIgnored private var lastTrack: String?
    @ObservationIgnored private var lastArtwork: Data?
    @ObservationIgnored var looksUpCovers: () -> Bool
    @ObservationIgnored var openSettings: () -> Void = {}
    @ObservationIgnored private var lastLook: [AnyHashable] = []
    @ObservationIgnored private var lookedUpCovers: Bool
    @ObservationIgnored private let covers: CoverFinder
    @ObservationIgnored private let lookupDelay: Double
    @ObservationIgnored private var lookup: (track: String, task: Task<Void, Never>)?

    init(music: MusicSource, sound: SystemAudioTap = SystemAudioTap(), covers: CoverFinder = .online(), lookupDelay: Double = 0.15,
         settings: IslandSettings = IslandSettings()) {
        self.settings = settings
        looksUpCovers = { settings.looksUpCovers }
        lookedUpCovers = settings.looksUpCovers
        self.covers = covers
        self.lookupDelay = lookupDelay
        self.music = music
        self.sound = sound
        music.onChange = { [weak self] in self?.songChanged() }
        applySettings()
        settings.onChange = { [weak self] in self?.settingsChanged() }
    }

    /// The colour of the bars.
    var barColor: Color { settings.colorsBars ? Color(accent) : .white }

    /// Also called when Reduce Transparency changes.
    func applySettings() {
        isGlass = settings.background == .glass && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        geometry?.floats = settings.popsOut
        state.pausedLinger = settings.pausedLinger
        lastLook = [settings.background, settings.clarity, settings.showsGlow, settings.popsOut]
    }

    private func settingsChanged() {
        let oldLook = lastLook
        applySettings()
        if lastLook != oldLook { state.previewUntil = .now + 2 }
        if settings.looksUpCovers != lookedUpCovers {
            lookedUpCovers = settings.looksUpCovers
            coverSettingChanged()
        }
        refresh()
    }

    func setGeometry(_ geometry: NotchGeometry?) {
        self.geometry = geometry
        applySettings()
        state.hasNotch = geometry != nil
        refresh()
    }

    var isFullScreen: Bool { state.isFullScreen }

    func setFullScreen(_ isFullScreen: Bool) {
        guard state.isFullScreen != isFullScreen else { return }
        state.isFullScreen = isFullScreen
        refresh()
    }

    func setHovering(_ hovering: Bool) {
        guard hoverTarget != hovering else { return }
        hoverTarget = hovering
        hoverTask?.cancel()
        let delay = settings.opening.delay
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(hovering ? delay : 0.28))
            guard !Task.isCancelled, let self else { return }
            if hovering, !self.state.hovering, self.settings.tapsTrackpad {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            self.state.hovering = hovering
            self.refresh()
        }
    }

    func openPlayer() {
        guard let song = music.current else { return }
        let running = song.pid.flatMap { NSRunningApplication(processIdentifier: $0)?.bundleURL }
        let url = song.bundleID.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) } ?? running
        if let url { NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
    }

    private func songChanged() {
        let song = music.current
        let wasPlaying = state.isPlaying
        state.hasSong = song != nil
        state.isPlaying = song?.isPlaying ?? false
        if state.isPlaying { state.pausedSince = nil }
        else if wasPlaying || state.pausedSince == nil { state.pausedSince = .now }

        if let song, song.trackID != lastTrack || song.artwork != lastArtwork {
            let isNewSong = song.trackID != lastTrack
            // The song already playing at launch needs no announcement.
            if isNewSong, lastTrack != nil, settings.announcesSongs { state.peekUntil = .now + 2.5 }
            lastTrack = song.trackID
            lastArtwork = song.artwork
            withAnimation(.easeInOut(duration: 0.5)) { updateLook(song) }
        }
        lookUpCover()
        refresh()
    }

    /// Asks online only when the player sent no cover. The drawn one stays up until an answer comes.
    func lookUpCover() {
        // Also when the song goes away for a moment, or its unfinished search would never be repeated.
        if let lookup, lookup.track != music.current?.trackID {
            lookup.task.cancel()
            self.lookup = nil
        }
        guard let song = music.current else { return }
        guard lookup == nil, song.artwork == nil, looksUpCovers(), let query = CoverQuery(song: song) else { return }
        let track = song.trackID
        lookup = (track, Task { [weak self, covers, lookupDelay] in
            guard let data = await covers.cover(for: query, after: lookupDelay), !Task.isCancelled, let self,
                  var song = self.music.current, song.trackID == track, song.artwork == nil,
                  CoverPicture.small(from: data) != nil else { return }
            song.artwork = data
            withAnimation(.easeInOut(duration: 0.25)) { self.updateLook(song) }
        })
    }

    /// After the setting changes: drop back to the drawn cover, or go and find the real one.
    func coverSettingChanged() {
        lookup?.task.cancel()
        lookup = nil
        if let song = music.current { withAnimation(.easeInOut(duration: 0.5)) { updateLook(song) } }
        lookUpCover()
    }

    private func updateLook(_ song: NowPlaying) {
        recipe = CoverRecipe(title: song.title, artist: song.artist)
        let picture = song.artwork.flatMap(CoverPicture.small)
        cover = picture.map { NSImage(cgImage: $0, size: .zero) }
        if let image = picture {
            accent = SongPalette.accent(from: image)
        } else {
            accent = recipe.colors[1]
        }
    }

    private func refresh() {
        let next = state.presentation(at: .now)
        if next != presentation {
            let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            withAnimation(still ? .easeOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.76)) {
                presentation = next
            }
        }
        // Reduce Motion keeps the bars still, so there is nothing to listen for.
        let listens = settings.followsSound && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if listens, state.isPlaying, next != .hidden { sound.start() } else { sound.stop() }

        timer?.cancel()
        guard let date = state.nextChange(after: .now) else { return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(date.timeIntervalSinceNow + 0.02))
            if !Task.isCancelled { self?.refresh() }
        }
    }
}
