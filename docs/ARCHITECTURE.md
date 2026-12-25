# Island: how it works

Swift 6.2 package, macOS 26+, Apple Silicon. SwiftUI and AppKit, no outside packages, no Xcode project. What it should do is in [`PRD.md`](PRD.md).

## Flow

```
player (Firefox, Music, ...)
  -> macOS now-playing service
  -> Resources/nowplaying.js, inside /usr/bin/osascript
  -> JSON lines on stdout -> MusicSource -> IslandModel -> SwiftUI views
  <- commands on stdin    <- MusicSource <- buttons

system audio -> SystemAudioTap -> BandSplitter -> bars
pointer      -> AppDelegate mouse monitors -> IslandModel -> IslandState -> Presentation
IslandSettings (UserDefaults) -> IslandModel
```

## Files

| File | Job |
|---|---|
| `Resources/nowplaying.js` | Reads and controls the current player. The only code touching MediaRemote |
| `Music/MusicSource.swift` | Runs the helper, restarts it, sends commands, shows a guess until the player answers |
| `Music/NowPlaying.swift` | Song model, JSON decoding, tidying browser titles |
| `Music/CoverFinder.swift` | Online cover lookup and cache. **The only network code** |
| `Sound/SystemAudioTap.swift` | Core Audio tap on all system sound |
| `Sound/BandSplitter.swift` | Sound to four bar heights |
| `Look/SongPalette.swift`, `Look/GeneratedCover.swift` | Song colour and shrinking covers to 360 px; drawn cover |
| `Shell/IslandState.swift` | Pure rules for which state to show, and when it next changes |
| `Shell/FullScreen.swift` | Pure rule for whether a full-screen app covers the notch screen. Checked on space and app changes, and every second while something plays |
| `Shell/NotchGeometry.swift` | Pure sizes, positions and hover zone. `floats` = popped out |
| `Shell/IslandSettings.swift` | Every saved setting except Open at login, which macOS keeps |
| `Shell/IslandModel.swift` | Joins music, sound, pointer and settings |
| `Shell/IslandPanel.swift` | The see-through window, and the right-click menu's host view |
| `Shell/SettingsWindow.swift`, `Views/SettingsView.swift` | Settings |
| `IslandApp.swift` | Entry point |
| `Shell/AppDelegate.swift` | Placement, mouse monitors, full-screen check, menu |
| `Views/IslandView.swift` | Joined or floating layout, background, glow |
| `Views/GlassCard.swift` | Liquid Glass, and `GlassLook`: how clarity maps to shade, frost and text shadow |
| `Views/OpenView.swift`, `ClosedView.swift`, `BarsView.swift`, `IslandShape.swift` | Contents and outline |

Paths are under `Sources/Island/` unless they start with `Resources/`.

The app icon is `Resources/AppIcon.png` (1024 px, standard Mac icon shape). `bundle.sh` makes `AppIcon.icns` from it. The owner's original is `docs/logo/island logo.svg`, which has a checkerboard painted into it, so do not use that file directly.

## Helper protocol

`osascript -l JavaScript nowplaying.js stream`

- **Out:** one JSON object per line, only on change. `{}` means nothing is playing. `artwork` is base64, sent only when it changes.
- **In:** `send toggle`, `send next`, `send previous`, `seek <seconds>`, one per line. It exits when stdin closes.
- **Polling:** 0.5 s playing, 0.9 s otherwise, 0.08 s for 3 s after a command. A poll only asks whether anything changed; the details are read on a change, for 5 s after it, and every 3 s.

## Saved data

| What | Where |
|---|---|
| Settings | UserDefaults, domain `dev.faw7an.island`: `background`, `clarity`, `popsOutDark`, `popsOutGlass`, `showsGlow`, `colorsBars`, `followsSound`, `announcesSongs`, `pausedLinger` (0 = never), `looksUpCovers`, `opening`, `tapsTrackpad` |
| Covers | `~/Library/Caches/dev.faw7an.island/covers`. An empty file means "no match", for a week. Above 400 files the oldest go |

## Decisions, and what went wrong before

| Decision | Reason |
|---|---|
| Helper runs in `osascript` | macOS gives now-playing data only to Apple's own programs. Unofficial; a macOS update can break it |
| Our own helper, not `mediaremote-adapter` | Owner's choice. That project is a fallback only with their OK |
| Commands go to the running helper | Starting `osascript` for each press took about 0.8 s. Now 0-18 ms |
| `Number(data.length)` in the helper | JXA returns large integers as strings, so the plain comparison never saw stdin close |
| The sound tap is made only when `followsSound` is on | Making it is what brings up the permission prompt |
| Audio connects off the main thread | Waiting for the permission prompt froze the app |
| Tap hears all system sound | Firefox plays through child processes. The cost: bars react to other sounds while music plays |
| Silence for 2 s counts as "no real sound" | Without permission macOS delivers silence, not an error |
| Mouse monitors toggle `ignoresMouseEvents` | Lets clicks through everywhere except the visible island |
| Glass pops out by default | Joined to the notch it shows the menu bar and the window below as two bands. No tint or gradient fixes that |
| `_hasActiveAppearance`, `_hasKeyAppearance`, `_hasMainAppearance` overridden in `IslandPanel` | macOS draws glass milky in windows without focus, and the island never has it. Private; if they stop working, glass only looks duller |
| No outward corner curves on joined glass | Glass bends light into dark specks there |
| Clear glass always keeps some shade | Without it, white text vanishes over a white page |
| Full screen is told by the Dock's window and a second menu bar strip, not by a missing menu bar | On a Mac with a notch, macOS lists a menu bar window in full screen too, so the first check never hid the island. Recorded window lists are in `FullScreenTests.swift` |
| Bars are plain layers with a timer (`BarsLayerView`), not SwiftUI | Redrawing them through SwiftUI 24 times a second was about 95% of the app's work while playing |
| `SystemAudioTap.levels` is not observed | Every reading would redraw the island |
| Settings window is thrown away on closing | Its hidden preview kept redrawing and made the app about three times busier until it quit |
| Signed with the hardened runtime | Without it another program could load code into the app (tried, it worked) and so perhaps use its audio permission (not tried). Sound still arrives with it |
| Song texts cut at 300 characters, lengths over 11 days ignored | Tidying a title of 20,000 brackets took 87 s in a debug test, on the main thread; a huge length would crash the clock |
| Helper output is cut only at `\n` | `bytes.lines` also cuts at U+2028, which titles may contain |
| Settings window catches Escape in `sendEvent` | The form swallows it before `cancelOperation` |

## Testing

```sh
swift test                # all automated tests
./scripts/bundle.sh       # builds and signs build/Island.app
./scripts/sample.sh start # runs a copy with a made-up song, without touching real music
./scripts/sample.sh stop  # restores the owner's settings and the installed app
```

- **Glass has to be judged on the real notch.** Drawing it to an image shows nothing, and a test window hid the "two layers" problem.
- Screen-control tools may not find the app by name, because it has no Dock icon and Spotlight may not have indexed it. A temporary copy with `LSUIElement` false and the `.regular` activation policy got past that once.
- Wait for a result in tests, up to a limit. Fixed sleeps failed whenever the Mac was busy.
- Run one Swift build at a time in this folder; two block each other.

## README screenshots

`docs/images/` was drawn on 2026-12-25 by a throwaway program, not kept, that put the real `IslandView` and `SettingsView` over a painted sunset, fed `MusicSource.receive(line:)` a made-up song, and captured only its own window. Redo them when the look changes, and never with the owner's real music or screen.

## Cover speed

Saved covers show at once. A new one waits 0.15 s (so skipping does not search every song), then searches while already connecting to the picture server, and downloads 300 px, about twice what the player shows on a Retina screen.

## Resource use

Measured 2026-12-25 on an M2 with `proc_pid_rusage`, old and new builds in turn. Millions of instructions per second; CPU percentages swing too much to compare.

| While | Before | After |
|---|---|---|
| App, made-up rhythm | 32 | 7 |
| App, real sound | 26 | 11 |
| App, after Settings was opened once | 92 | 7 |
| Helper, 500 KB cover, settled (fake player) | 71-77 | about 18 |
| Helper, nothing playing | 23 | 6.5 |

The Settings row and this are from one run each: a 3000 px cover took 29 MB before, 16 MB after. The bar timer raised wakeups with real sound from about 4 to 25 a second, but energy still fell from 2.7 to 1.0 mW. Launch to helper start: about 0.21 s, unchanged.

## Releases

```
push to dev  -> GitHub Actions: test and build
push to main -> test and build -> GitHub release v0.1.<run> -> cask in faw7an/homebrew-tap
```

- `VERSION` holds major.minor; the workflow run number is the last part. `bundle.sh` writes both into the app through `ISLAND_VERSION` and `ISLAND_BUILD`.
- **Not notarized.** There is no paid Apple Developer account, so releases are ad-hoc signed and the cask's postflight step removes `com.apple.quarantine` from `Island.app`. This bypasses Gatekeeper on purpose. **The cask cannot start the app:** Homebrew runs postflight steps in a sandbox that denies opening apps (`deny lsopen`). Tried in 0.1.9 and removed; do not work around it.
- **Never release a locally built app.** `bundle.sh` signs with an Apple Development certificate if it finds one, which would put the owner's identity in the app.
- An ad-hoc signature changes with every build, so macOS may ask for audio permission again after an update.
- The runner has an older Xcode than the owner's Mac, so glass may look different in release builds.
- The cask update needs the `HOMEBREW_TAP_GITHUB_TOKEN` secret. Without it that job skips and still shows green; with a token that cannot write to the tap, the job fails after the GitHub release is already out.
