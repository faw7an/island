# Handoff: Island

Last updated: 2026-12-25. Read this first, then [`docs/PRD.md`](docs/PRD.md) and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## 1. Target agent and task

- **For:** the next Claude Code, Codex or OpenCode session
- **Task:** none assigned. The app works and v0.1.11 is released. Ask the owner what they want next; section 3 lists what is still open.

## 2. Where things stand

- Music player, settings window, Liquid Glass and the pop-out option are built.
- Island was fully removed from the owner's Mac on 2026-12-25 (app, builds, settings, covers, audio permission), twice, so they could test a clean Homebrew install. They did not want their old settings kept.
- Atoll was removed from the Mac on 2026-12-25 at the owner's request.
- The owner's settings start from the defaults again. Do not reset whatever they choose next. They used to like Liquid Glass at almost full clarity, popped out.
- All 72 automated tests passed on the last run.
- `/Applications/Island.app` is a local build with the changes below, installed on 2026-12-25 over the Homebrew 0.1.11 copy so the owner can try them. Homebrew still lists 0.1.11.
- **Added 2026-12-25:** the "Bars follow the real sound" switch (off by default, so no audio prompt on a new install), with the README, PRD, architecture notes and Settings screenshot updated to match. The owner approved the idea on 2026-12-25. Also: the made-up bars now move at random, one by one, instead of as a wave crossing them (**Owner**). v0.1.11 and older ask for audio as soon as music plays.
- **Reviewed and sped up on 2026-12-25.** Freeze and crash from hostile titles and lengths, hardened signing, bars as plain layers, a lighter helper, smaller covers, Settings freed on closing, cache limits. Numbers and reasons are in `docs/ARCHITECTURE.md`.
- On 2026-12-25 the README got screenshots (`docs/images/`), KCDBar's README was redesigned the same way, and `faw7an/homebrew-tap` became a general tap page for Island, KCDBar and Vitals. Pushing KCDBar's `main` always publishes a release unless the commit says `[skip ci]`.

| Document | Use |
|---|---|
| `docs/PRD.md` | What it does, what the owner decided, what is out of scope |
| `docs/ARCHITECTURE.md` | Files, helper protocol, decisions and past mistakes, testing |
| `docs/plans/island-music.md`, `docs/superpowers/specs/2026-12-24-island-music-design.md` | History of version 1. Out of date where they disagree with the two above |

## 3. Still open

**Waiting for the owner**
- Trying the new sound switch: the bars with it off, the prompt on turning it on, and the real bars after allowing.
- Their opinion of the pop-out option, which was added last.
- Whether Escape closes Settings. It passes an automated test but did nothing when sent by a screen-control tool.

**Checked by the owner on 2026-12-25**
- Closing and opening the lid while music plays: the bars keep working. A freeze was suspected from reading the code, but the owner could not reproduce it.
- The island hides over a full-screen movie in Firefox. Other players and players with their own full screen are only covered by tests.

**Never checked**
- How Liquid Glass looks in the Homebrew build, which is made with an older Xcode than the installed copy.
- Switching to headphones mid-song, a long sleep, output devices with a microphone.
- The song-change banner and hiding of paused songs, on screen with real music.
- Open at login, since it changes the Mac's startup.
- How the hover delay and trackpad tap feel.
- Reduce Transparency and Reduce Motion, on screen.
- From the 2026-12-25 review, on screen: dragging the progress bar while the song changes, closing the lid while hovering, moving the pointer at the top of a full-screen app, the bars during the opening and banner animations, and the lighter helper with a real song playing.
- Whether the hardened runtime still gets sound in an ad-hoc signed release. It does with the owner's development certificate.
- "Previous" was accepted by Firefox, but the song was not seen to change.

**Suggested, not started**
- Covers for movies. The owner asked for a suggestion only. Recommended: a drawn film-style cover with the title when the player sends no picture. Real posters would need a movie database such as TMDB (an API key, and sending what people watch), so off by default. Ask before building either.

**Known small problems, not fixed**
- The full-screen check does not count Split View, and may take a maximised window for full screen when the menu bar auto-hides.
- Reduce Motion does not cover every animation.
- A muted browser tab makes the bars use the made-up rhythm.
- The release workflow trusts `actions/*@v4` and the tap workflow at `@main`, which receives the tap token. Pinning them to commit hashes would be safer.

**Limits from outside**
- Firefox sent no cover and allowed no seeking on the pages tried.

## 4. Files to change

None for now. For a new feature, write `docs/plans/<feature>.md` and update this section. The file map is in `docs/ARCHITECTURE.md`.

## 5. Constraints

- **Ask first** before pausing or skipping the owner's music, adding a dependency, or taking over the screen.
- **No GPL code** from Atoll or Boring Notch. `mediaremote-adapter` only with the owner's OK.
- **Network:** only the cover lookup in `CoverFinder.swift`. No logged song titles, no saved audio.
- The island must never take keyboard focus or block clicks outside its shape. The Settings window may take focus.
- Judge glass on the real notch, never from a rendered image.
- Do not edit `../vitals`. It is a reference only.
- The Mac has 8 GB of memory and little free disk space; a build failed on 2026-12-25 because the disk was full. Check with `df -h /System/Volumes/Data` if a build fails oddly.

## 6. Verification

```sh
swift test
./scripts/bundle.sh
./scripts/sample.sh start   # look at it with a made-up song, then:
./scripts/sample.sh stop
```

There must be no failures or build warnings. To install, quit the running island, then:

```sh
ditto build/Island.app /Applications/Island.app && open /Applications/Island.app   # replaces the Homebrew copy
```

Quitting: right-click the island > Quit Island. Say plainly what was checked on screen and what was not.

## 7. Git and remote state

- **Remote:** `origin` = https://github.com/faw7an/island (public). `dev` tracks `origin/dev`, `main` tracks `origin/main`. Current branch: `dev`. Nothing is left uncommitted.
- **Last release:** v0.1.11 from `54f35fb` (fix: harden against bad titles, cut CPU use by more than half), also in the Homebrew cask. Put `[skip ci]` in the commit message when a push to `main` changes only `install-check.yml`, or it publishes a release.
- **Work on `dev`.** Pushing it only builds and tests. To release, once `dev` is green:

  ```sh
  git switch main && git merge --ff-only dev && git push origin main && git switch dev
  ```

  Pushes that only change Markdown or `docs/` do not release; to release anyway: `gh workflow run release.yml -R faw7an/island --ref main`. How releases work: `docs/ARCHITECTURE.md`.
- **Homebrew:** `brew install --cask faw7an/tap/island`. The cask is `Casks/island.rb` in `faw7an/homebrew-tap`. It bypasses Gatekeeper for `Island.app`, and the README, cask and release notes must keep saying so.
- **Cask updates are automatic.** `HOMEBREW_TAP_GITHUB_TOKEN` failed on 0.1.9 but worked on 0.1.11. If it fails again (`403`), update the cask by hand (`V=0.1.x`), in a clone of the tap:

  ```sh
  gh release download v$V -R faw7an/island -D /tmp/island-$V
  python3 scripts/update_cask.py --root . --artifacts-dir /tmp/island-$V --tap-repository faw7an/homebrew-tap \
    --cask island --version $V --release-tag brew-island-$V --asset-map '{"on_arm":"Island-macos-arm64.zip"}'
  gh release create brew-island-$V /tmp/island-$V/Island-macos-arm64.zip -R faw7an/homebrew-tap --title "island $V" --notes "Not notarized; the cask bypasses Gatekeeper."
  git add Casks/island.rb README.md && git commit -m "chore(cask): update island to $V" && git push origin main
  ```
- **After a cask change,** test a real install: `gh workflow run install-check.yml -R faw7an/island`.
- **The runner has Swift 6.3.3,** older than the owner's Mac. It crashed on a method passed straight to `Binding(set:)` and gave up on one long expression.
- This repository commits with a GitHub noreply address. Commit or push only when the owner asks. No `Co-Authored-By` or "Generated with" lines.
