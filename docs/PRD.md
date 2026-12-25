# Island: product requirements

Last updated: 2026-12-25. Version 0.1, in daily use by the owner.

**Owner** = decided or asked for by the owner. **Call** = chosen by Claude and open to change.

## Purpose

A personal Dynamic Island for the Mac's notch. Atoll is the inspiration, but the look and the code should be the owner's own, with room for more features later. Music came first and is all it does today.

It is for one person on one Mac: a MacBook with a notch, macOS 27.2.1. There is no App Store release. Since 2026-12-25 anyone can install it with Homebrew (**Owner**), but it is still designed for the owner's Mac.

## Goals

1. See at a glance that music is playing, from any player, including browsers.
2. Control it without switching apps and without noticeable delay.
3. Feel alive and well made: fluid opening, colours from the song, bars that move with the sound.
4. Let the owner choose the look.

## Must not happen

- Hiding from users that the Homebrew install bypasses Gatekeeper. The README, the cask and the release notes all say so (**Owner**).
- Taking keyboard focus when the island opens, or blocking clicks around it.
- Using code from Atoll or Boring Notch. Both are GPL-3.0; ideas only.
- Sending anything off the Mac except the agreed cover lookup.
- Logging song titles, or saving or sending audio.
- Noticeable CPU use while nothing plays.

## What it does today

### Island

| State | When | Shows |
|---|---|---|
| Plain notch | No song, or paused longer than the setting | Nothing beyond the notch |
| Closed | Playing, or recently paused | Small cover on the left, four `\|\|\|\|` bars on the right (**Owner**) |
| Banner | About 2.5 s after the song changes | Title and artist beside the notch (**Call**) |
| Open | Pointer over the island | The player |
| Hidden | No notch, or a full-screen app, even with the pointer on the notch (**Owner**) | Nothing |

**Player:** cover on the left; title, then smaller artist, then controls underneath (**Owner**: controls below the name, narrower, clear text hierarchy). Progress bar and times along the bottom, and a gear for settings.

- Buttons respond at once. The owner noticed a delay in the first version.
- Buttons the player does not support are dimmed.
- Clicking the cover brings the playing app to the front.
- Browser titles such as "Artist - Song (Official Video)" are split into song and artist.
- Reduce Motion swaps springs for fades and stills the bars. Reduce Transparency forces the dark background.

### Covers

1. The cover the player sends.
2. Otherwise Apple's public music search (**Owner** approved, on by default). It sends the title and artist only.
3. Otherwise a cover drawn from the title and artist, always the same for the same song.

The owner wants covers to arrive without being noticed: saved ones at once, new ones in about a second.

### Installing

The island should start right after installing (**Owner**). Homebrew forbids casks to open apps, so the documented install command does it: `brew install ... && open ...`.

### Bars

They move to a made-up rhythm. A setting makes them follow the real sound, and only then does macOS ask for audio permission. It is off by default, so a new user is not met by a "record your system audio" prompt (**Owner**).

### Settings window

Opens in the centre of the screen (**Owner**) from the gear, from right-click > Settings…, or by opening the app again.

| Setting | Choices | Default |
|---|---|---|
| Background | Dark, Liquid Glass (**Owner**) | Dark |
| Pop out below the notch | On or off, remembered for each background (**Owner**) | Dark off, Glass on |
| Clarity (Glass only) | Slider, Frosted to Clear (**Owner**) | Middle |
| Glow from the cover (Dark only) | On or off | On |
| Bars match the cover's colour | On or off | On |
| Bars follow the real sound | On or off | Off (**Owner**) |
| Show the name when the song changes | On or off | On |
| Hide a paused song after | 10 s, 30 s, 2 min, Never | 30 s |
| Find missing covers online | On or off | On |
| Opens when you hover | Right away, After a moment, After a pause | Right away |
| Trackpad tap when it opens | On or off | On |
| Open at login | On or off | Off |

It has a live preview, Reset to Defaults and Quit. Changing the look also holds the real island open for 2 seconds.

## Design decisions to keep

- **"Glow"** is the chosen dark look: solid black with the cover's colour glowing behind it.
- **Glass must look like real Liquid Glass**, bending what is behind it, not a tinted sheet.
- **Glass pops out by default.** The owner rejected joined glass several times as "two layers", then loved the floating card. Joined glass exists only as an option.
- **Open size:** 360 x 146 pt joined; a 360 x 122 pt card, 8 pt below the notch, when popped out. The owner found an earlier shape too square.

## Not included

Calendar, battery, weather, file shelf, lock screen, lyrics, volume, screens without a notch, App Store release. The owner has not asked for any of these. Ask before starting one.

## Is it working?

- A song in Firefox shows up within about a second.
- Controls react at once and really change the player.
- Typing in another app is not interrupted when the island opens.
- The island recovers by itself if its helper is killed.
- Text stays readable over a white page at every clarity.

What has and has not been checked is listed in [`bridge.md`](../bridge.md).
