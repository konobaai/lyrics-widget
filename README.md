<p align="center"><img src="docs/icon.png" width="128" alt="Lyrics app icon"></p>

<h1 align="center">Lyrics</h1>

<p align="center">Live lyrics for the song playing in Apple Music, in the Dynamic Island, on the Lock Screen and on the Home Screen.</p>

## Features

- **Live Activity and Dynamic Island.** The current line and the next one change in time with the song. Touch and hold the Dynamic Island to see more, or turn it off in the app and keep lyrics on the Lock Screen only.
- **Widgets.** Small, medium and large for the Home Screen, plus two for the Lock Screen.
- **Original language.** Korean songs show Korean lyrics, Japanese songs show Japanese lyrics and English songs show English lyrics. The app avoids romanized copies when the original is available.
- **Themes.** Liquid Glass (default), Midnight, Sunset, Forest, and Album Color, which follows the cover.
- **Another version when the match is wrong.** Tap "Wrong lyrics?" to pick one. The app remembers your choice.

## How to use it

1. Play a song in Apple Music.
2. Open Lyrics and allow access to Apple Music.
3. Tap **Start Live Activity** and allow location while using the app ([why?](#why-does-it-ask-for-location)).
4. To add a widget, touch and hold an empty spot on the Home Screen, then tap **Edit > Add Widget > Lyrics**.

## Build it

You need Xcode 27 and an iPhone or simulator with iOS 26 or later. There are no packages to install.

1. Clone the repository and open `LyricsWidget.xcodeproj`.
2. To run on an iPhone, create `Config/Local.xcconfig` with your Apple team ID. Git ignores this file.

   ```
   DEVELOPMENT_TEAM = YOURTEAMID
   ```

3. If you aren't on the original team, replace `com.konobaai.lyricswidget` with your own identifier everywhere it appears: the Xcode project, `Config/LyricsWidget.entitlements` and `Shared/WidgetSong.swift`.
4. Run the `LyricsWidget` scheme.

The simulator has no Music app, so there the app plays through three sample songs by itself.

Run the tests with the command below. Change the name if you don't have that simulator.

```bash
xcodebuild test -project LyricsWidget.xcodeproj -scheme LyricsWidget -destination "platform=iOS Simulator,name=iPhone 17"
```

## How it works

1. The app reads the current song and position from the Music app. It never controls playback.
2. It searches [LRCLIB](https://lrclib.net), a community lyrics database, and picks the synced version that best fits the song's language, length and album. Lyrics it finds are saved on the device, so they load right away next time.
3. It updates the Live Activity whenever the line changes, and checks for skips and new songs twice a second.
4. It hands the widgets a whole song at a time, and they move through the lines by themselves.

| Folder | What's inside |
|---|---|
| `App/` | The app: Apple Music, lyrics search, themes and settings |
| `Widget/` | The Live Activity, Dynamic Island and widgets |
| `Shared/` | Code both of them use |
| `Tests/` | Unit tests |
| `Config/` | App settings and permissions |

### Why does it ask for location?

iOS pauses apps soon after you leave them, which would freeze the lyrics. An active location session keeps the app awake. The app asks for approximate location only, and never reads, saves or sends it. You can turn this off with **Keep running when locked**, but the lyrics will then stop when you leave the app.

## Privacy

There are no accounts, analytics or ads. The only data the app sends is the song's title and artist, to LRCLIB, to find the lyrics.

## Limits

- It works with the Apple Music app only, and not every song has synced lyrics on LRCLIB.
- iOS ends a Live Activity after eight hours. Open the app and tap **Start Live Activity** again.
- Widgets can run a second or two behind, because iOS decides when they redraw. It also limits how often they reload, so they may fall behind after many skips.
- Home Screen widgets only look like glass when the Home Screen uses the Clear or Tinted style.

## Lyrics and copyright

Lyrics belong to their owners. The ones on LRCLIB are contributed by its community and aren't licensed for commercial use, so treat this as a personal project. This repository contains no lyrics.

Apple Music, iPhone and Dynamic Island are trademarks of Apple Inc. This project isn't affiliated with Apple or LRCLIB.
