# Island: music player (v1)

> **History.** This is the approved design for version 1. Settings, Liquid Glass and the pop-out card came later. For today's behaviour see `docs/PRD.md`.

Status: built
Mockup: `.superpowers/brainstorm/7875-1798136710/content/personality.html` ("Glow")

"Decided" = chosen by the owner. "Call" = filled in by Claude, open to change.

## Why

A personal Dynamic Island for the Mac. Atoll is the inspiration, but this one should be the owner's own: its look, its code, and room to add features later. Music comes first.

## Goals

- See at a glance that music is playing, from any player, including Firefox.
- Control it without switching apps.
- Feel alive: fluid opening, song colours, bars that move with the sound.

## Not in v1

Calendar, battery, weather, file shelf, lock screen, lyrics, volume, settings window, App Store release.

## Must not happen

- Stealing keyboard focus, or blocking clicks on the menu bar or windows around it.
- Copying Atoll's code. It is GPL-3.0; borrow ideas only.
- Sending audio off the Mac, or sending song titles anywhere except the agreed cover lookup (owner approved 2026-12-24: title and artist to Apple's music search, only when the player sends no cover, on by default, off from the right-click menu).
- Using noticeable CPU while nothing is playing.

## Approaches

| Approach | Trade-off | Result |
|---|---|---|
| Fresh Swift app | Full control and small, but we build the notch window ourselves | **Decided** |
| Restyled copy of Atoll | Works at once, but large and GPL | Rejected |
| Control Spotify and Apple Music directly | Official, but does not cover Firefox | Rejected |

For reading and controlling music: **our own helper (decided)** instead of `mediaremote-adapter`. That project is the fallback, only with the owner's OK.

## What it looks like (decided: Glow)

**Closed, playing:** the notch grows a little to each side. Small cover on the left, four `||||` bars on the right in the song's colour. Same height as the notch.

**Open:** 360 x 146 pt (owner asked for narrower than 400, then less square). Cover on the left with the song's colour glowing behind it. On the right: bold title, smaller dimmed artist, then previous, play/pause, next underneath. Progress bar with small times along the bottom. For browsers, "Artist - Song (Official Video)" is split into song and artist.

## How it behaves (calls)

- **Open and close:** hover opens after about 60 ms; leaving closes after about 280 ms. Springy, and it can reverse midway.
- **Paused:** bars settle into dots and the cover shrinks slightly. After 30 seconds the closed island tucks back into the notch.
- **Nothing playing:** looks like the plain notch. Hovering shows "Nothing playing".
- **New song:** colours blend, and the island widens for about 2.5 seconds to show the title.
- **Bars:** follow the real sound (bass to treble) once macOS audio permission is granted. Without permission they move with a simulated rhythm. Audio is analysed in memory, never saved, and only while playing.
- **Cover:** use the one the player sends. Otherwise draw one from the title and artist, so a song always gets the same cover.
- **Song colour:** taken from the cover and lightened when it is too dark to see on black.
- **Click the cover:** brings the playing app to the front.
- **Right-click:** Launch at Login, Quit.
- **Full-screen apps:** the closed island hides.
- **Screens:** built-in notch screen only. With the lid shut, it hides.
- **Unsupported controls:** dimmed when the player does not offer them.
- **Reduce Motion:** fades replace springs, and the bars hold still.

## Constraints

- macOS 26 or later, Apple Silicon. Swift package with a bundle script and no Xcode project, like Vitals. No outside packages.
- macOS only gives now-playing data to Apple's own programs, so the helper runs through one that ships with macOS. Unofficial; a macOS update can break it.
- Atoll must be quit while this runs.
- Sign local builds with the existing Apple Development identity, so the audio permission should survive rebuilds.

## Parts

| Part | Job |
|---|---|
| Helper | Reports the current song and changes; sends play/pause, next, previous, seek |
| Music source | Runs the helper, restarts it if it dies, and is the only code that knows how music is read |
| Sound levels | Turns system audio into four bar heights |
| Island state | Decides closed, peeking, open or hidden. No drawing, so it is easy to test |
| Island window | Sits on the notch and lets clicks through outside its shape |
| Views | Closed island, open player, bars, generated cover |

## Known and unproven

- Proven on macOS 27.2.1: reading title, artist, album, duration and position from Firefox through `osascript`.
- Proven later: live updates, play/pause, next, audio capture. Firefox sends no cover and allows no seeking for the pages tried.

**Build order:** helper first, with live updates and controls. If either fails, stop and talk to the owner before building visuals.

## Done when

- A song in Firefox shows up within a second, and every control works on it.
- Bars follow the sound, and stop on pause.
- Typing in another app is never interrupted by opening the island.
- If the helper is killed, the island recovers by itself.
- State, helper parsing, colour choice and generated covers have automated tests.

## Left to the builder

Which Apple program hosts the helper, exact spring values, how sound is split into four bars, and file layout.
