# Vortex

A full-featured Instagram-inspired social media and messaging app built with Flutter, Firebase, Supabase Storage, and the **Sine** music & synchronized lyrics engine.

## Features
- **Full Instagram UI (OLED Dark & Crisp Light Mode)**: Authentic Instagram layout across Home Feed, Stories, Explore Mosaic, Reels, Direct Messages, Notes, Activity, and Profile.
- **Instagram Notes with Music & Synchronized Lyrics**: Powered by [Sine](https://github.com/taezeem14/Sine) — attach any song with a 30-second clip scrubber, animated equalizer badges, live karaoke word-by-word lyrics, translation, romanization, heart likes, and quick DM replies.
- **Home Feed & Stories**: Script wordmark dropdown (`For You` / `Following`), multi-photo carousels, double-tap heart burst, inline music playback, rainbow story gradient rings, Close Friends green rings, Story Music Stickers with live synced lyrics, and Story Highlights.
- **Direct Messages**: Floating Notes tray, customizable gradient Chat Themes, double-tap ❤️ message reactions, pinned messages, voice messages with playback speed (`1x / 1.5x / 2x`), WebRTC voice/video calling, and playable shared Sine Music Cards with lyrics.
- **Profile**: Avatar Story ring + floating Profile Note bubble, Followers/Following sheets, Profile Music bar, Story Highlights, and 3-column Posts / Reels / Saved grids.
- **Explore & Reels**: Staggered Instagram mosaic Explore grid, live Accounts / Audio / Posts / Tags search, and full-screen vertical Reels with real-time comments.

## CI/CD Release Pipeline
APKs are built and released automatically via GitHub Actions (`.github/workflows/release.yml`):
- Every push to `main` runs `flutter analyze`, `flutter test`, builds the release APK, and uploads it as a GitHub Actions artifact.
- Pushing any `v*` tag (e.g., `git tag v1.0.0 && git push origin v1.0.0`) automatically publishes a GitHub Release with `Vortex-<tag>.apk`.

## Supabase Storage Setup
Run `supabase_storage_policy.sql` once in your Supabase Dashboard SQL Editor to allow public read/upload access on the `vortex-media` storage bucket.
