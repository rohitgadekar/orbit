# Velar Native macOS App (SwiftUI + MenuBarExtra + Desktop WidgetKit)

Native macOS SwiftUI client for Velar featuring:
- **macOS Desktop Layout (`NavigationSplitView` + `.inspector`):** Collapsible sidebar (`Home`, `Songs`, `Albums`, `Artists`, `Playlists`, `Loved`, `Offline`, `Your Playlists`, `Settings`), toolbar search, Sort By menus (`Last Added`, `Title A–Z`, `Most Played`, etc.), and native right-side Queue Inspector.
- **Persistent Bottom Player Bar & Immersion Mode:** `MacPlayerBar` with AirPlay (`AVRoutePickerView`), live audio format detection (`FLAC 24-BIT`, `MP3 320KBPS`, etc.), capsule scrubber, volume control, and expandable `NowPlayingOverlayView` with side-by-side artwork + 60fps Apple Music–style left-to-right word-sweep lyrics.
- **Menu Bar Mini-Player (`MenuBarExtra`):** Live playback controls and track status directly in the macOS top Menu Bar.
- **Desktop & Notification Center Widgets (`VelarMacWidgetExtension`):** Small, Medium, and Large interactive widgets synced via App Group `group.com.velar.music.mac`, displaying last played or curated tracks when idle.
- **Keyboard Shortcuts:** `⌘P` Play/Pause, `⌘→` Next, `⌘←` Previous, `⌘L` Lyrics, `⌘U` Queue, `⌘↑` / `⌘↓` Volume.

## Setup & Running in Xcode

1. Open `VelarMac/VelarMac.xcodeproj` in Xcode.
2. Verify signing Team & App Group `group.com.velar.music.mac` on both `VelarMac` and `VelarMacWidgetExtension` targets.
3. Select **My Mac** and press **Cmd + R**.
