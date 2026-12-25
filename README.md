<div align="center">

<img src="Resources/AppIcon.png" width="128" alt="Island app icon: a palm on a small beach at sunset, with music bars glowing in the water">

# Island

**A Dynamic Island for your MacBook's notch.**

See what's playing, and control it, without leaving what you're doing.

<img src="docs/images/player.png" width="720" alt="The open player under the notch, with the cover, song, controls and progress">

</div>

## Install

Needs macOS 26 or later, Apple Silicon and a MacBook with a notch.

```sh
brew install --cask faw7an/tap/island && open /Applications/Island.app
```

This installs Island and opens it. It has no Dock icon or window: **play a song and look at the notch.** Right-click the island for Settings, where you can turn on **Open at login**, or to quit.

```sh
brew upgrade --cask island && open /Applications/Island.app   # update
brew uninstall --cask island                                  # remove
```

Add `--zap` when removing to delete its settings and saved covers too.

> **Heads-up: installing this bypasses Gatekeeper.** Island is not notarized by Apple, because I don't have a paid Apple Developer account. The Homebrew cask removes the quarantine flag from `Island.app`, so macOS skips its safety check for this app. [What that means, and how to avoid it](#this-install-bypasses-gatekeeper).

### The bars and your system audio

The four small bars move to a made-up rhythm, and Island asks for no audio permission. If you want them to follow the real music, turn on **Settings > Music > Bars follow the real sound**. macOS then asks if Island may "record your system audio".

| | Off (default), or Don't Allow | On and allowed |
|---|---|---|
| **Bars** | Made-up rhythm, not in time with the song | Follow the real bass and treble |
| **Song, cover, controls and everything else** | Work | Work just the same |

- **Why such a big permission for four bars?** macOS has no smaller one. Any app that reacts to the sound of other apps needs it.
- **What Island does with it:** while a song is playing, it measures how loud the sound is, from bass to treble, and throws the sound away at once. It never saves or sends it. That covers all sound on the Mac at that moment, not only the music. The code is in [`SystemAudioTap.swift`](Sources/Island/Sound/SystemAudioTap.swift).
- **Said no by mistake?** Allow it in System Settings > Privacy & Security > Screen & System Audio Recording, then reopen Island.
- **It may ask again after an update** if this is on, because the app has no Apple Developer ID.

## What it does

It works with anything macOS lists as now playing, including browsers.

<table>
<tr>
<td width="40%"><b>Playing.</b> The cover sits on the left of the notch and moving bars on the right.</td>
<td width="60%"><img src="docs/images/closed.png" alt="The closed island beside the notch, with a small cover and moving bars"></td>
</tr>
<tr>
<td width="40%"><b>Song changes.</b> The title and artist show for a moment.</td>
<td width="60%"><img src="docs/images/banner.png" alt="The island widened to show the new song's title and artist"></td>
</tr>
<tr>
<td width="40%"><b>Hover.</b> The player opens with play/pause, skip and a progress bar. Click the cover to jump to the app that is playing.</td>
<td width="60%"><img src="docs/images/hover.png" alt="The open player in the dark look, glowing with the cover's colour"></td>
</tr>
<tr>
<td width="40%"><b>Liquid Glass.</b> Prefer glass? Switch the background, and choose how clear it is.</td>
<td width="60%"><img src="docs/images/glass.png" alt="The player as a Liquid Glass card floating below the notch"></td>
</tr>
</table>

It stays out of the way: it never takes keyboard focus, tucks away a while after you pause, and hides while an app is in full screen, such as a movie.

## Settings

<img src="docs/images/settings.png" width="300" align="right" alt="The Settings window with a live preview and the look and music options">

Click the gear in the player, right-click the island, or open the app again.

- **Look:** dark or Liquid Glass, glow from the cover, coloured bars, and whether the player pops out below the notch
- **Music:** song-change banner, [bars that follow the real sound](#the-bars-and-your-system-audio), how long a paused song stays, and finding missing covers online
- **Behaviour:** how quickly it opens, a trackpad tap, and opening at login

<br clear="right">

*Screenshots show the real interface with a made-up song.*

## This install bypasses Gatekeeper

Gatekeeper is the macOS check on apps from the internet. Downloads get a `com.apple.quarantine` flag, and on first launch macOS blocks a flagged app unless Apple has notarized it. Notarizing needs a paid Apple Developer account. Island is only *ad-hoc signed*, which shows the file is intact but not who made it.

So the [cask](https://github.com/faw7an/homebrew-tap/blob/main/Casks/island.rb) has a **postflight** step that Homebrew runs after every install and upgrade:

```ruby
postflight_steps do
  run "/usr/bin/xattr",
      args: ["-dr", "com.apple.quarantine", "{{appdir}}/Island.app"],
      sudo: false
end
```

- **This deliberately bypasses Gatekeeper.** Without the flag, macOS does not make its first-launch check, and Apple has not scanned this app for malware.
- **It affects `Island.app` only.** It does not turn Gatekeeper off, touch other apps or use `sudo`.
- **You are trusting this repository instead of Apple.** [GitHub Actions](.github/workflows/release.yml) builds each release from the commit it names, and the cask pins the download's SHA-256 checksum. That shows the file has not changed since it was published, not that it is safe.

**Prefer not to bypass it?** Build it yourself (below), so nothing is downloaded as an app. Or download the zip from [Releases](https://github.com/faw7an/island/releases), try to open the app, then choose **Open Anyway** in System Settings > Privacy & Security.

## Build from source

Needs macOS 26 or later, Apple Silicon and Xcode.

```sh
swift test
./scripts/bundle.sh && open build/Island.app
```

To check the look with a made-up song, run `./scripts/sample.sh start`, then `./scripts/sample.sh stop`.

More: [what it should do](docs/PRD.md), [how it works](docs/ARCHITECTURE.md), [current state](bridge.md).

## Good to know

- **Quit Atoll first.** Both apps use the notch.
- **Reading the current song is unofficial.** macOS only shares it with Apple's own programs, so `Resources/nowplaying.js` runs inside `osascript`. A macOS update could break it; everything that depends on it is in `MusicSource.swift` and that script.
- **Some players offer less.** Websites may not send a cover or allow seeking. When a cover is missing, the song title and artist are sent to Apple's music search to find it; Settings can turn that off. If there is no close match, one is drawn instead. Found covers are kept in `~/Library/Caches/dev.faw7an.island`. Also, unavailable buttons are dimmed.
- **Glass uses three private AppKit methods** (`IslandPanel.swift`) so it looks alive in a window without focus. If macOS drops them, the glass turns milky.
- It only shows on a screen with a notch, and it hides while an app is in full screen, such as a movie.

## License

[MIT](LICENSE)
