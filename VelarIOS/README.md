# Velar Native iOS App (SwiftUI + WidgetKit + Dynamic Island)

Native SwiftUI iOS client for Velar featuring:
- **Native SwiftUI UI & Navigation**: `TabView` (`Home`, `Library`, `Playlists`, `Loved`, `Profile`), `NavigationStack`, `.searchable`, `.contextMenu`, `.refreshable`, haptic feedback, and Titanium/Obsidian styling.
- **Native Lossless Audio Engine**: `AVPlayer` + `AVAudioSession` background playback (`FLAC`, `WAV`, `ALAC`, `MP3`), `AVRoutePickerView` (AirPlay), `MPNowPlayingInfoCenter` & `MPRemoteCommandCenter` lock-screen controls, and local offline downloads (`Documents/OfflineTracks`).
- **Apple Music–Style Synced Lyrics**: LRCLIB synced lyrics with 60fps `TimelineView` word-by-word left-to-right sweep (`WordFlowLayout`) and tap-to-seek.
- **Dynamic Island & Lock Screen Live Activity (`ActivityKit`)**: Compact, minimal, and expanded Dynamic Island controls + live `ProgressView(timerInterval:)` and interactive Play/Pause/Prev/Next buttons.
- **Home Screen & Lock Screen Widgets (`WidgetKit` + `AppIntents`)**: Interactive `systemSmall`, `systemMedium`, `systemLarge`, `accessoryRectangular`, and `accessoryCircular` widgets synced via the `group.com.velar.music` App Group.

## Setup & Running in Xcode

1. **Install Xcode** from the Mac App Store (or Developer Portal).
2. **Verify Credentials**:
   `VelarIOS/Config/Secrets.xcconfig` is pre-populated (gitignored) from `.env.local`. See `VelarIOS/Config/Secrets.xcconfig.example` if configuring manually.
   *(Note: URLs in `.xcconfig` must escape `//` as `https:/$()/...`.)*
3. **Regenerate Xcode Project (if you edit `project.yml`)**:
   ```bash
   cd VelarIOS
   xcodegen generate
   ```
4. **Open `VelarIOS/Velar.xcodeproj` in Xcode**:
   - Select both the **`Velar`** target and **`VelarWidgetExtension`** target under **Signing & Capabilities**.
   - Choose your Apple Developer **Team** and update the Bundle Identifier & App Group (`group.com.velar.music`) if needed for your team.
   - Select an iOS Simulator (e.g. **iPhone 16 Pro** for Dynamic Island) or your iPhone, and press **Cmd + R**!
