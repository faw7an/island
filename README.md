<img src="Resources/AppIcon.png" width="128" alt="Island app icon: a palm on a small beach at sunset, with music bars glowing in the water">

# Island

A personal Dynamic Island for the Mac's notch. For now it does one thing: music.

> **Heads-up: installing this bypasses Gatekeeper.** Island is not notarized by Apple, because I don't have a paid Apple Developer account. The Homebrew cask removes the quarantine flag from `Island.app`, so macOS skips its safety check for this app. [What that means, and how to avoid it](#this-install-bypasses-gatekeeper).

## Install

Needs macOS 26 or later, Apple Silicon and a MacBook with a notch.

```sh
brew install --cask faw7an/tap/island && open /Applications/Island.app
```

The second part starts it, because Homebrew does not let a cask start an app by itself. It has no Dock icon or window. Play a song and look at the notch. Right-click the island for Quit and Settings, where you can turn on **Open at login**.

```sh
brew upgrade --cask island && open /Applications/Island.app   # update
brew uninstall --cask island                                  # remove; add --zap to delete settings and saved covers too
```

## What it does

- **Closed:** the song's cover on the left, moving bars on the right.
- **Hover:** opens the player, with play/pause, skip and progress.
- **Click the cover:** jumps to the app that is playing.
- **Gear, or right-click > Settings:** dark or Liquid Glass background, how clear the glass is, whether it pops out below the notch, and music and hover options. Opening the app again also shows it.

It works with anything macOS lists as now playing, including browsers.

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
- **Audio permission** lets the bars follow the real sound. Without it they move to a made-up rhythm. Sound is analysed in memory and never saved or sent. Change it in System Settings > Privacy & Security > Screen & System Audio Recording. macOS may ask again after an update, because the app has no Developer ID.
- **Reading the current song is unofficial.** macOS only shares it with Apple's own programs, so `Resources/nowplaying.js` runs inside `osascript`. A macOS update could break it; everything that depends on it is in `MusicSource.swift` and that script.
- **Some players offer less.** Websites may not send a cover or allow seeking. When a cover is missing, the song title and artist are sent to Apple's music search to find it; Settings can turn that off. If there is no close match, one is drawn instead. Found covers are kept in `~/Library/Caches/dev.faw7an.island`. Also, unavailable buttons are dimmed.
- **Glass uses three private AppKit methods** (`IslandPanel.swift`) so it looks alive in a window without focus. If macOS drops them, the glass turns milky.
- It only shows on a screen with a notch, and it hides while an app is in full screen, such as a movie.

## License

[MIT](LICENSE)
