# Island Music Player Implementation Plan

> **History: this plan is finished, do not run it again.** The boxes were never ticked; progress was kept elsewhere. What was not checked is in `bridge.md`. For today's design see `docs/PRD.md` and `docs/ARCHITECTURE.md`.

> **For agentic workers:** Work task by task, in order. In Claude Code use superpowers:executing-plans or superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A macOS app that turns the notch into a music island: cover and moving bars when closed, the "Glow" player when open.

**Architecture:** A small script runs inside Apple's `osascript`, which is allowed to read now-playing data, and prints JSON lines. `MusicSource` turns those into `NowPlaying` values. A pure `IslandState` decides the presentation, and SwiftUI views in a non-activating `NSPanel` draw it.

**Tech Stack:** Swift 6.2 package, SwiftUI + AppKit, Core Audio process taps, Accelerate, Swift Testing. No outside packages.

**Spec:** `docs/superpowers/specs/2026-12-24-island-music-design.md`
**Visual reference:** `.superpowers/brainstorm/7875-1798136710/content/personality.html`, first island ("Glow")

## Global Constraints

- macOS 26 or later, Apple Silicon. Swift package plus bundle script, no Xcode project, no outside packages.
- App name `Island`, bundle ID `dev.faw7an.island`, `LSUIElement` true (no Dock icon).
- Never copy code from Atoll or Boring Notch (GPL-3.0).
- No network requests. Never log song titles. Never write audio to disk.
- The island never becomes the key window and never activates the app.
- **Do not run `git init`, commit or push.** The owner does that when ready.
- Quit Atoll before manual checks; ask the owner first.

## Review Focus

1. Live streams report no duration: show no times and disable seeking, never divide by zero (Task 2).
2. Switching to headphones mid-song: bars recover on the new output device (Task 6).
3. Skipping quickly: a late cover from the previous song must not appear on the new one (Task 3).
4. Very long titles: truncate with an ellipsis; controls never move (Task 5).
5. Sleep, wake, or closing the lid: the island returns to the notch in the right place (Task 4).

## Files

| File | Responsibility |
|---|---|
| `Package.swift`, `Resources/Info.plist`, `scripts/bundle.sh` | Build and bundle |
| `Resources/nowplaying.js` | Helper: `stream`, `send`, `seek` |
| `Sources/Island/Music/NowPlaying.swift` | Model and JSON decoding |
| `Sources/Island/Music/MusicSource.swift` | Runs, restarts and commands the helper |
| `Sources/Island/Look/SongPalette.swift`, `GeneratedCover.swift` | Song colour and fallback cover |
| `Sources/Island/Shell/IslandState.swift`, `NotchGeometry.swift` | Pure state and placement |
| `Sources/Island/Shell/IslandPanel.swift`, `AppDelegate.swift`, `IslandApp.swift` | Window and app lifecycle |
| `Sources/Island/Views/` `IslandView`, `ClosedView`, `OpenView`, `BarsView`, `IslandShape` | Drawing |
| `Sources/Island/Sound/BandSplitter.swift`, `SystemAudioTap.swift` | Real sound levels |
| `Tests/IslandTests/` | One test file per tested type |

---

### Task 1: Prove the helper (go/no-go gate)

**Files:** Create `Resources/nowplaying.js`

**Interfaces, produces:**
- `osascript -l JavaScript Resources/nowplaying.js stream` prints one JSON object per line, on change only:
  `{"title","artist","album","duration","elapsed","timestamp","rate","bundleID","pid","trackID","artwork","commands"}`
  `timestamp` is Unix seconds. `artwork` is base64 and sent only when it changes. `commands` is an array of the names below, or null if unknown. Nothing playing prints `{}`.
- `... nowplaying.js send toggle|next|previous` and `... nowplaying.js seek <seconds>`; exit 0 on success.

- [ ] **Step 1: Write `stream`.** Load `/System/Library/PrivateFrameworks/MediaRemote.framework`. Read `MRNowPlayingRequest.localNowPlayingItem.nowPlayingInfo` and `localNowPlayingPlayerPath.client` (both confirmed on macOS 27.2.1). Poll every 0.5 s while running the run loop, print only on change, flush each line, and exit when the parent process dies.
- [ ] **Step 2: Write `send` and `seek`.** Bind `MRMediaRemoteSendCommand(int, id)` (toggle = 2, next = 4, previous = 5) and `MRMediaRemoteSetElapsedTime(double)` with `ObjC.bindFunction`.
- [ ] **Step 3: Check live updates.** Run `stream` for two minutes with music in Firefox. Change song, pause, resume, then close the tab. Expected: each shows within 1 s, and closing prints `{}` or another active player.
- [ ] **Step 4: Check controls.** Ask the owner first, since this interrupts their music. Expected: toggle, next, previous and seek all visibly work on a Firefox playlist.
- [ ] **Step 5: Check cover art and cost.** Record whether any player sends `artwork`. Average CPU of the `osascript` process stays below 1%.
- [ ] **Step 6: Decide.** If updates or controls fail, try hosting a small library of our own in `/usr/bin/perl` with the same interface. If that also fails, **stop and report to the owner**. Do not add `mediaremote-adapter` without their OK. Write the results in the spec under "Known and unproven".

### Task 2: Package and song model

**Files:** Create `Package.swift` (follow `../vitals/Package.swift`), `Sources/Island/IslandApp.swift` (minimal entry point), `Sources/Island/Music/NowPlaying.swift`; Test `Tests/IslandTests/NowPlayingTests.swift`

**Interfaces, produces:**
```swift
enum MediaCommand: String, CaseIterable, Sendable { case toggle, next, previous, seek }
struct NowPlaying: Equatable, Sendable {
  var title, artist, album, trackID: String
  var duration: Double?            // nil when missing, zero or not finite
  var elapsed: Double, timestamp: Date, rate: Double
  var bundleID: String?, pid: Int32?
  var artwork: Data?
  var commands: Set<MediaCommand>? // nil = unknown, treat as all allowed
  var isPlaying: Bool { get }      // rate > 0
  func position(at: Date) -> Double
  func progress(at: Date) -> Double?
  func allows(_: MediaCommand) -> Bool
  static func decode(line: String) throws -> NowPlaying?  // nil for "{}"
}
```

- [ ] **Step 1: Write failing tests:**
  - `emptyObjectIsNothing`: `decode("{}") == nil`; `garbageThrows`: `decode("not json")` throws
  - `positionAdvances`: elapsed 10, rate 1, 5 s later gives 15; rate 0 stays 10; never exceeds duration
  - `liveStreamHasNoProgress`: duration 0 or missing gives `progress == nil` and `allows(.seek) == false`
  - `unknownCommandsAllowed`: commands nil gives `allows(.next) == true`; `["toggle"]` gives false
- [ ] **Step 2:** Run `swift test`. Expected: compile failure for the missing type.
- [ ] **Step 3:** Implement. When `trackID` is missing, build it from title, artist and album.
- [ ] **Step 4:** Run `swift test`. Expected: PASS.

### Task 3: Music source

**Files:** Create `Sources/Island/Music/MusicSource.swift`; Test `Tests/IslandTests/MusicSourceTests.swift`

**Interfaces, consumes:** `NowPlaying.decode`. **Produces:**
```swift
@MainActor @Observable final class MusicSource {
  private(set) var current: NowPlaying?
  init(command: [String])          // executable and arguments, so tests can use a fake
  func start(); func stop()
  func send(_ command: MediaCommand); func seek(to seconds: Double)
  func receive(line: String)       // called for each output line
}
nonisolated func restartDelay(attempt: Int) -> Double  // 0.5, 1, 2, 4 ... capped at 30
```

- [ ] **Step 1: Write failing tests:**
  - `badLineKeepsLastSong`: valid line then garbage leaves `current` unchanged
  - `coverCarriesOver`: same `trackID` without artwork keeps the cover
  - `coverDoesNotLeak`: new `trackID` without artwork gives `artwork == nil`
  - `restartDelay`: attempts 0, 1, 2, 10 give 0.5, 1, 2, 30
  - `restartsAfterExit`: fake `/bin/sh -c` helper that prints one line and exits is launched again within 2 s
- [ ] **Step 2:** Run `swift test --filter MusicSourceTests`. Expected: FAIL.
- [ ] **Step 3:** Implement with `Process` and `Pipe`. Buffer partial lines. Reset the attempt count after 10 s of healthy running. `send(.toggle)` flips play state immediately and lets the next helper line correct it.
- [ ] **Step 4:** Run `swift test`. Expected: PASS.

### Task 4: Island window and state

**Files:** Create `Sources/Island/Shell/{IslandState,NotchGeometry,IslandPanel,AppDelegate}.swift`, `Sources/Island/Views/{IslandShape,IslandView}.swift`, `Resources/Info.plist`, `scripts/bundle.sh`; Modify `IslandApp.swift`; Test `Tests/IslandTests/{IslandStateTests,NotchGeometryTests}.swift`

**Interfaces, produces:**
```swift
enum Presentation: Equatable { case hidden, notch, closed, peek, open }
struct IslandState {
  var hovering: Bool, hasSong: Bool, isPlaying: Bool, isFullScreen: Bool, hasNotch: Bool
  var pausedSince: Date?, peekUntil: Date?
  func presentation(at: Date) -> Presentation
}
struct NotchGeometry {
  let screenFrame: CGRect, notch: CGRect
  init?(screenFrame: CGRect, safeTop: CGFloat, leftArea: CGRect?, rightArea: CGRect?) // nil without a notch
  func frame(for: Presentation) -> CGRect  // always centred on the notch, touching the screen top
}
```
Sizes: `notch` = the notch; `closed` = notch + 44 pt each side; `peek` = notch + 130 pt each side; `open` = 400 x 166. Closed and peek keep the notch height.

- [ ] **Step 1: Write failing tests.** State priority, highest first:
  - no notch gives `.hidden`; full screen gives `.hidden` unless hovering
  - hovering gives `.open`, with or without a song; no song gives `.notch`
  - before `peekUntil` gives `.peek`; playing gives `.closed`
  - paused 29 s gives `.closed`, 31 s gives `.notch`
  - geometry: no side areas gives `nil`; every frame shares the notch's centre X and the screen's top edge
- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement both types.
- [ ] **Step 4:** Run `swift test`. Expected: PASS.
- [ ] **Step 5: Build the window.** Borderless `NSPanel` with `.nonactivatingPanel`, `canBecomeKey` and `canBecomeMain` false, level just above the menu bar, joining all Spaces and full-screen Spaces. Keep the panel at a fixed maximum size and animate the shape inside it. Clicks outside the visible shape must reach whatever is underneath. Pick the screen by its notch, not `NSScreen.main`.
- [ ] **Step 6: Wire behaviour.** Open after 60 ms of hover, close 280 ms after leaving. Song change sets `peekUntil` to 2.5 s ahead, but not for the first song after launch. Recalculate on screen-parameter change and on wake. The shape has concave top corners; bottom radius is 12 closed and 30 open. Use one interruptible spring for size changes.
- [ ] **Step 7: Bundle.** Adapt `../vitals/scripts/bundle.sh` without the icon steps. Copy `nowplaying.js` into Resources. Sign with the "Apple Development" identity if present, otherwise ad hoc. `Info.plist` includes `NSAudioCaptureUsageDescription`: "Island listens to what's playing so its bars can move with the music. Nothing is recorded or sent anywhere."
- [ ] **Step 8: Check by hand.** Run `./scripts/bundle.sh && open build/Island.app`. Expected: black shape on the notch, opens on hover; typing in another app continues while it opens; menu bar items beside it still click; returns correctly after sleep and lid close.

### Task 5: Glow look and controls

**Files:** Create `Sources/Island/Look/{SongPalette,GeneratedCover}.swift`, `Sources/Island/Views/{ClosedView,OpenView,BarsView}.swift`; Modify `IslandView.swift`, `AppDelegate.swift`; Test `Tests/IslandTests/{SongPaletteTests,GeneratedCoverTests}.swift`

**Interfaces, consumes:** `MusicSource`, `NowPlaying`, `Presentation`. **Produces:**
```swift
struct RGB: Equatable, Sendable { var r, g, b: Double; var luminance: Double { get } }
enum SongPalette { static func accent(from: CGImage) -> RGB }
struct CoverRecipe: Equatable { init(title: String, artist: String); var style: Int; var colors: [RGB] } // 3 styles, 3 colours
struct BarsView: View { init(levels: [Double], color: Color) } // 4 levels, 0...1
```

- [ ] **Step 1: Write failing tests:**
  - `darkCoverIsReadable`: solid black and solid navy images give an accent with contrast against black of at least 4.5
  - `vividWins`: 80% grey, 20% orange image gives an orange accent
  - `sameSongSameCover`: equal title and artist give equal recipes; use a stable hash, not Swift's `Hasher`
  - `emptyTitleWorks`: empty strings still give three colours
- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement palette and recipe. Run `swift test`. Expected: PASS.
- [ ] **Step 4: Closed and peek views.** 22 pt cover left, four 2.5 pt bars right. Peek also shows the title. Keep the area behind the camera empty. Bars use a simulated rhythm for now and settle to dots on pause.
- [ ] **Step 5: Open view, matching the mockup.** 78 pt cover (radius 15) with the accent glow behind it; title and artist, one line each, truncated; three controls at 36 pt; progress bar with times. Dragging previews and sends one `seek` on release. No duration hides the times and the bar. Commands that are not allowed are dimmed. No song shows a crossed-out note and "Nothing playing".
- [ ] **Step 6: Extras.** Clicking the cover activates the app from `pid`, or `bundleID` if that fails. Right-click menu: Launch at Login (`SMAppService.mainApp`) and Quit. Every control has an accessibility label. Reduce Motion replaces springs with fades and holds the bars still.
- [ ] **Step 7: Check by hand** with Firefox and Apple Music: every control works, colours blend on song change, a 120-character title does not move the controls, and a live stream shows no broken times.

### Task 6: Bars that follow the sound

**Files:** Create `Sources/Island/Sound/{BandSplitter,SystemAudioTap}.swift`; Modify `ClosedView.swift`, `AppDelegate.swift`; Test `Tests/IslandTests/BandSplitterTests.swift`

**Interfaces, produces:**
```swift
struct BandSplitter { init(sampleRate: Double); mutating func levels(for samples: [Float]) -> [Double] }
@MainActor @Observable final class SystemAudioTap {
  private(set) var levels: [Double]?   // nil = unavailable, use simulated rhythm
  func start(); func stop()
}
```
Bands: 40-150, 150-600, 600-2500 and 2500-10000 Hz. 1024-sample window; fast rise, slow fall.

- [ ] **Step 1: Write failing tests:** silence gives four levels below 0.05; sine waves at 80, 300, 1200 and 5000 Hz each make bands 0, 1, 2 and 3 the loudest, at both 44.1 and 48 kHz; every level stays within 0...1 for full-scale noise.
- [ ] **Step 2:** Run `swift test --filter BandSplitterTests`. Expected: FAIL.
- [ ] **Step 3:** Implement with Accelerate's FFT. Run again. Expected: PASS.
- [ ] **Step 4: Build the tap.** Use `CATapDescription`, `AudioHardwareCreateProcessTap` and a private aggregate device. Tap only the playing process if possible, otherwise all system audio. Do no allocation or locking in the audio callback. Destroy the tap and device on stop. Rebuild both when the default output device changes.
- [ ] **Step 5: Wire it.** Run only while playing and while the bars are visible. If permission is denied or setup fails, `levels` stays nil and the simulated rhythm continues, without asking again.
- [ ] **Step 6: Check by hand.** Bars track a bass-heavy song and stop on pause; they recover within 2 s after switching to headphones; denying permission still gives moving bars; the macOS audio-capture indicator goes away on pause.

### Task 7: Final check

**Files:** Create `README.md` (what it is, build and run, permission, known limits, Atoll conflict)

- [ ] **Step 1:** `swift test` passes and `swift build -c release` has no warnings.
- [ ] **Step 2:** Kill the helper process. Expected: the island recovers by itself.
- [ ] **Step 3:** With nothing playing for a minute, Island plus its helper average below 1% CPU.
- [ ] **Step 4:** Walk through every "Done when" line in the spec and report each result, including failures.
