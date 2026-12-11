# Velar Android (Native Kotlin + Jetpack Compose)

Native Android hi-res audio player built with **Kotlin**, **Jetpack Compose (Material 3)**, **AndroidX Media3 (ExoPlayer + MediaSessionService)**, **Palette**, **Coil**, and **Jetpack Glance** home-screen widgets — matching the UI and lossless playback experience of `VelarIOS`.

## Requirements
- **Android Studio Ladybug (2024.2)** or newer
- **JDK 17**
- **Android SDK 35** (`minSdk = 26`, Android 8.0+)

## Setup & Build
1. Copy `secrets.properties.example` to `secrets.properties` (already generated automatically if `.env.local` was present) and fill in:
   ```properties
   SUPABASE_URL=https://YOUR_PROJECT.supabase.co
   SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
   ```
2. Open the `VelarAndroid/` directory in **Android Studio**.
3. Wait for Gradle Sync (downloads Gradle `8.10.2` and dependencies).
4. Run on an Android device or emulator (`Shift+F10`), or build via CLI:
   ```bash
   cd VelarAndroid
   gradle assembleDebug
   ```

## Architecture
- `com.velar.music.model` — `Song`, `Album`, `Artist`, `Playlist`, `SmartMix`, `LyricLine`, and `WidgetPlaybackSnapshot`
- `com.velar.music.data` — Supabase Auth & REST (`AuthRepository`, `CatalogRepository`), LRCLIB synced lyrics (`LyricsRepository`), local offline downloads (`OfflineRepository`), and Palette color extraction (`ArtworkPaletteHelper`)
- `com.velar.music.player` — Background `VelarPlaybackService` (`MediaSessionService` + `ExoPlayer`) for lock-screen / Bluetooth controls and `PlayerController`
- `com.velar.music.ui` — Floating bottom navigation bar (`Home`, `Library`, `Playlists`, `Loved`, `Profile`), Tidal-style floating Mini Player, Fullscreen Now Playing modal with 60fps Apple Music left-to-right word-sweep synced lyrics, hardware volume slider, and compact Queue bottom sheet
- `com.velar.music.widget` — `VelarGlanceWidget` supporting Small, Medium, and Large resizable home-screen layouts with direct Play/Pause/Prev/Next and track-row playback actions
