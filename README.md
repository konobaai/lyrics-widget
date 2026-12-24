# Lyrics

An iOS app that shows time-synced lyrics for the current Apple Music song in the Dynamic Island, a Live Activity and widgets.

Lyrics come from [LRCLIB](https://lrclib.net), a community database, in the song's original language. They are not licensed for commercial use.

**Status:** lyrics work in the app, Live Activity, Dynamic Island and widgets, with five color themes. Open the app and start the Live Activity to keep them in time.

## Build
Needs Xcode 27 and iOS 26 or later. To run on an iPhone, create `Config/Local.xcconfig` with your Apple team ID:

    DEVELOPMENT_TEAM = YOURTEAMID
