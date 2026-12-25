import Foundation

enum MediaCommand: String, CaseIterable, Sendable {
    case toggle, next, previous, seek
}

/// What the current player reports, plus the maths to know where the song is right now.
struct NowPlaying: Equatable, Sendable {
    var title: String
    var artist: String
    var album: String
    var trackID: String
    /// Nil for live streams, which report no usable length.
    var duration: Double?
    var elapsed: Double
    var timestamp: Date
    var rate: Double
    var bundleID: String?
    var pid: Int32?
    var artwork: Data?
    /// Nil when the player does not say, which is treated as everything allowed.
    var commands: Set<MediaCommand>?

    var isPlaying: Bool { rate > 0 }

    var displayTitle: String { webParts?.title ?? title }
    var displayArtist: String { webParts?.artist ?? artist }

    private var isFromBrowser: Bool {
        let browsers = ["org.mozilla.", "com.google.Chrome", "com.apple.Safari", "com.apple.WebKit", "com.brave.",
                        "com.microsoft.edgemac", "company.thebrowser.", "app.zen-browser."]
        return bundleID.map { id in browsers.contains(where: id.hasPrefix) } ?? false
    }

    /// Whether these are likely a real song and artist. Browsers also report ordinary videos,
    /// so there it takes an "Artist - Song" title or an album.
    var namesASong: Bool {
        !isFromBrowser || !album.isEmpty || title.contains(/\S\s[-–—]\s\S/)
    }

    /// Video sites put "Artist - Song (Official Video)" in the title and the channel in the artist.
    /// Music apps report proper names, so only browsers are tidied.
    private var webParts: (title: String, artist: String)? {
        guard isFromBrowser else { return nil }
        let tag = /\s*[\(\[][^\)\]]*(official|video|audio|lyric|visuali[sz]er)[^\)\]]*[\)\]]/.ignoresCase()
        let clean = title.replacing(tag, with: "").trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, clean != "-" else { return nil }
        guard let dash = clean.firstRange(of: /\s[-–—]\s/) else { return (clean, artist) }
        return (String(clean[dash.upperBound...]), String(clean[..<dash.lowerBound]))
    }

    func position(at date: Date) -> Double {
        let moved = max(0, date.timeIntervalSince(timestamp)) * rate
        return min(max(0, elapsed + moved), duration ?? .infinity)
    }

    func progress(at date: Date) -> Double? {
        duration.map { position(at: date) / $0 }
    }

    func allows(_ command: MediaCommand) -> Bool {
        if command == .seek, duration == nil { return false }
        return commands?.contains(command) ?? true
    }

    /// About eleven days. Some live streams report a huge length instead of none.
    private static let longest = 1_000_000.0

    /// Decodes one helper line. An empty object means nothing is playing.
    static func decode(line: String) throws -> NowPlaying? { try decode(line: Data(line.utf8)) }

    static func decode(line: Data) throws -> NowPlaying? {
        let raw = try JSONDecoder().decode(Raw.self, from: line)
        // Web pages choose these. Tidying a title of 20,000 brackets took over a minute in a test.
        let title = String((raw.title ?? "").prefix(300)), artist = String((raw.artist ?? "").prefix(300))
        let album = String((raw.album ?? "").prefix(300))
        guard !title.isEmpty || !artist.isEmpty else { return nil }
        return NowPlaying(
            title: title,
            artist: artist,
            album: album,
            trackID: raw.trackID ?? [title, artist, album].joined(separator: "\u{1f}"),
            duration: raw.duration.flatMap { $0 > 0 && $0 < longest ? $0 : nil },
            elapsed: raw.elapsed ?? 0,
            timestamp: raw.timestamp.map(Date.init(timeIntervalSince1970:)) ?? .now,
            rate: raw.rate ?? 0,
            bundleID: raw.bundleID,
            pid: raw.pid,
            artwork: raw.artwork.flatMap { Data(base64Encoded: $0) },
            commands: raw.commands.map { Set($0.compactMap(MediaCommand.init)) }
        )
    }

    private struct Raw: Decodable {
        var title, artist, album, trackID, bundleID, artwork: String?
        var duration, elapsed, timestamp, rate: Double?
        var pid: Int32?
        var commands: [String]?
    }
}
