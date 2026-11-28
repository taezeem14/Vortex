# ⚡ VORTEX — Next-Gen Instagram Social & Messaging Client (Powered by Sine)

<div align="center">

```
  ██╗   ██╗ ██████╗ ██████╗ ████████╗███████╗██╗  ██╗
  ██║   ██║██╔═══██╗██╔══██╗╚══██╔══╝██╔════╝╚██╗██╔╝
  ██║   ██║██║   ██║██████╔╝   ██║   █████╗   ╚███╔╝ 
  ╚██╗ ██╔╝██║   ██║██╔══██╗   ██║   ██╔══╝   ██╔██╗ 
   ╚████╔╝ ╚██████╔╝██║  ██║   ██║   ███████╗██╔╝ ██╗
    ╚═══╝   ╚═════╝ ╚═╝  ╚═╝   ╚═╝   ╚══════╝╚═╝  ╚═╝
```

### *Pure social. Zero clutter. Live music & synchronized karaoke lyrics everywhere. ⚡🎵*

[![Version](https://img.shields.io/badge/Version-v1.0.1%20(Build%202)-0095F6?style=for-the-badge&logo=android&logoColor=white)](https://github.com/taezeem14/Vortex/releases/latest)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg?style=for-the-badge)](LICENSE)
[![Ads](https://img.shields.io/badge/Ads-ZERO%20ADS-success?style=for-the-badge&logo=adguard&logoColor=white)](https://github.com/taezeem14/Vortex)
[![Music Engine](https://img.shields.io/badge/Audio-Sine%20Synced%20Lyrics-FF0055?style=for-the-badge&logo=musicbrainz&logoColor=white)](https://github.com/taezeem14/Sine)
[![CI/CD](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/taezeem14/Vortex/actions)
[![Donate UPI](https://img.shields.io/badge/Donate-UPI%3A%207006616470%40fam-ff69b4?style=for-the-badge&logo=googlepay&logoColor=white)](#-support-the-project-upi)

<br/>

### [👉 📲 DOWNLOAD LATEST APK (v1.0.1)](https://github.com/taezeem14/Vortex/releases/latest/download/Vortex-v1.0.1.apk) 👈

*Tap above to download the latest GitHub Actions release APK, install on Android 7.0+ (API 24+), and enjoy ad-free social + messaging with live music & synced lyrics.*

<br/>

[🎧 Sister Project: Sine](https://github.com/taezeem14/Sine) • [📦 All Releases](https://github.com/taezeem14/Vortex/releases) • [🐛 Report Bug](https://github.com/taezeem14/Vortex/issues) • [💬 Request Feature](https://github.com/taezeem14/Vortex/issues)

</div>

---

## 📖 Table of Contents
- [What Is Vortex?](#-what-is-vortex)
- [What's New in v1.0.0](#-whats-new-in-v100)
- [Key Features](#-key-features)
- [Architecture & Music / Media Pipeline](#-architecture--music--media-pipeline)
- [Installation Guide](#-installation-guide)
  - [1. Direct GitHub Release APK](#1-direct-github-release-apk)
  - [2. ADB CLI Deployment](#2-adb-cli-deployment)
- [Gestures & Quick Controls](#-gestures--quick-controls)
- [Building from Source & Backend Setup](#-building-from-source--backend-setup)
- [CI/CD Automated APK Releases](#-cicd-automated-apk-releases)
- [Support the Project (UPI)](#-support-the-project-upi)
- [Credits & Sister Projects](#-credits--sister-projects)
- [Open Source Credits & Attribution (GPL-3.0)](#-open-source-credits--attribution-gpl-30)

---

## ⚡ What Is Vortex?

**Vortex** is an independent, ad-free social media and real-time messaging app for Android crafted by **Muhammad Taezeem Tariq** ([@taezeem14](https://github.com/taezeem14)) — the creator of **[Sine](https://github.com/taezeem14/Sine)**.

Vortex faithfully recreates **Instagram's signature OLED dark & crisp light design language** end-to-end — Feed, Stories, Highlights, Explore Mosaic, Reels, Notes, Direct Messages, WebRTC Voice/Video Calls, and Profile — and fuses it directly with **Sine's native YouTube/Piped music extraction & synchronized karaoke lyrics engine**.

- **Zero Ads & Zero Algorithmic Bloat**: Clean Instagram-grade social experience built with Flutter, Riverpod, Firebase, Hive offline caching, and Supabase Storage.
- **Music & Synchronized Lyrics Everywhere**: Attach any song from Sine's catalog to **Instagram Notes**, **Stories**, **Feed Posts**, **Reels**, **Profile Music**, and **Direct Messages** — complete with 30-second clip scrubbing, live word-by-word karaoke lyrics, instant translation, and romanization.
- **Instant Cursor-Paginated Feed with Hive Cache**: Opens immediately from local Hive storage while fetching fresh 15-post pages from Firestore in the background.
- **Built-in Moderation & MemeBot**: Exclusive `@taezeem` Owner badge, Admin Panel with user suspension & verification controls, and an automated SFW MemeBot.

---

## 🌟 What's New in v1.0.0

- **Complete Instagram UI Overhaul (OLED Black `#000000` & Crisp Light `#FFFFFF`)**:
  - Authentic 5-tab Instagram navigation bar (`Home`, `Explore`, `Reels`, `Messages` with live unread badge, and `Profile` avatar) plus `Grand Hotel` script wordmark with `For You` / `Following` switcher.
  - Full-bleed edge-to-edge Feed cards with multi-photo carousels, double-tap heart burst animation, inline song playback pills, saves, and real-time comments.
  - Rainbow Instagram Story gradient rings, Close Friends green rings (`#1CD14F`), Story Music Stickers with live synchronized lyrics overlays, likes, and instant DM replies.
  - Staggered 3-column Instagram Explore mosaic with live `Accounts`, `Audio`, `Posts`, and `Tags` search.
- **Instagram Notes + Live Sine Music & Synchronized Karaoke Lyrics**:
  - Floating 24-hour thought-cloud bubbles across the DM Inbox and Profile avatar with animated equalizer bars and scrolling song titles.
  - Tap any Music Note to open the live 30-second Sine audio sheet with real-time synchronized karaoke lyrics, one-tap translation/romanization, heart likes, and instant DM replies.
  - Share Notes to `Followers` or `Close Friends` with a full interactive 30-second clip scrubber.
- **Instagram Direct Messages & WebRTC Calls**:
  - Customizable gradient **Chat Themes** per conversation (`Default`, `Love`, `Ocean`, `Sunset`, `Midnight`, `Berry`), double-tap ❤️ message reactions, swipe-to-reply, pinned messages, voice notes (`1x` / `1.5x` / `2x`), and playable **Sine Music Card** messages.
  - Single Instagram pill composer with camera circle, voice recorder, gallery picker, Sine Music picker, and instant WebRTC audio/video calling.
- **Authentic Instagram Profile Experience**:
  - Avatar Story ring + floating Profile Note bubble, horizontal `Posts / Followers / Following` counters with interactive lists, **Profile Music** audio bar, **Story Highlights** row, and 3-column `Posts` / `Reels` / `Saved` grids.
- **Supabase Storage + Resilient Fallback & Automated GitHub Actions CI/CD**:
  - Migrated media storage to Supabase (`vortex-media`) with automatic Firebase Storage fallback, removed unused AI clutter, and wired automated GitHub Actions APK builds & Releases.

---

## 🚀 Key Features

| Category | Capability | Technical Details |
| :--- | :--- | :--- |
| **Music & Lyrics** | **Sine Streaming & Karaoke Engine** | Ported directly from [taezeem14/Sine](https://github.com/taezeem14/Sine): iTunes + YouTube/Piped discovery, multi-client `StreamResolverService`, 4-tier lyrics (`LRCLib` → `Netease` → `Lyrics.ovh`), `<mm:ss.xx>` karaoke sync, and Google GTX translation & romanization. |
| **Notes** | **24h Music & Thought Notes** | Floating bubbles above DMs and Profiles with 30-second clip scrubbing, live synced lyrics sheet, animated equalizer indicator, heart likes, DM replies, and Followers / Close Friends audience toggle. |
| **Feed** | **Cursor-Paginated For You & Following** | Riverpod `StateNotifier` pagination (15 posts/page via Firestore `startAfterDocument`) backed by instant `Hive` (`feedCache`) cold-start hydration and recency + affinity scoring. |
| **Stories** | **Gradient Rings, Stickers & Highlights** | 24-hour photo/video stories with Close Friends green rings, live Sine music stickers + synced lyric overlays, viewer lists, heart likes, DM replies, and permanent Profile Story Highlights. |
| **Messaging** | **Instagram DMs & Chat Themes** | Real-time Firestore chats with per-chat gradient themes, double-tap ❤️ reactions, pinned messages, reply threads, voice messages (`1x/1.5x/2x`), typing indicators, and playable Sine Music Cards. |
| **Calls** | **WebRTC Voice & Video Calls** | Peer-to-peer WebRTC signaling over Firestore with camera flip, mute, speaker toggle, and incoming call overlays. |
| **Reels & Explore** | **Full-Screen Reels & Mosaic Grid** | Vertical `PageView` Reels player with long-press pause, mute feedback, rotating audio disc, live comments, and staggered 3-column Explore discovery. |
| **Moderation** | **Admin Panel & SFW MemeBot** | Verified `@taezeem` Owner badge, user ban/unban & verified badge management, and automated SFW MemeBot posting. |

---

## 📐 Architecture & Music / Media Pipeline

```mermaid
flowchart TD
    A["Vortex Flutter UI (Instagram OLED / Light)"] --> B["Riverpod State Layer"]
    B --> C["Hive Local Cache (Instant Startup)"]
    B --> D["Firebase Auth & Cloud Firestore"]
    B --> E["Supabase Storage (vortex-media)"]
    E -- "Fallback" --> F["Firebase Storage"]

    A --> G["Sine Music & Lyrics Engine"]
    G --> H["CatalogService (iTunes + YouTube Search)"]
    G --> I["StreamResolverService (YouTube / Piped)"]
    G --> J["LyricsService (LRCLib -> Netease -> Lyrics.ovh)"]
    I & J --> K["AudioPreviewManager (just_audio 30s Loop + Synced Karaoke UI)"]
```

---

## 📲 Installation Guide

### 1. Direct GitHub Release APK
1. Download the latest release APK: [**Vortex-v1.0.1.apk**](https://github.com/taezeem14/Vortex/releases/latest/download/Vortex-v1.0.1.apk).
2. Open the `.apk` on your Android device (Android 7.0 Nougat / API 24 or newer).
3. If prompted, allow **Install from Unknown Sources** in Android Settings.
4. Launch **Vortex**, sign in, and start sharing posts, stories, DMs, and music notes immediately!

### 2. ADB CLI Deployment
If your Android device is connected via USB debugging:
```bash
adb install -r Vortex-v1.0.1.apk
```

---

## 🎮 Gestures & Quick Controls

| Gesture / Action | Location | Outcome |
| :--- | :--- | :--- |
| **Double-Tap Media** | Feed Posts / Reels | Triggers Instagram burst heart animation & likes the post |
| **Long-Press Video** | Reels / Stories | Pauses playback while held; releases to resume |
| **Tap Music Note Bubble** | DM Inbox / Profile | Opens live 30s Sine audio player with synced karaoke lyrics, heart & reply |
| **Tap Lyric Line** | Synchronized Lyrics View | Seeks audio preview directly to that lyric timestamp |
| **Double-Tap Message** | Direct Messages | Toggles ❤️ reaction on the message bubble |
| **Swipe / Long-Press Message** | Direct Messages | Quick reply, react, pin, or delete message |
| **Tap Wordmark (`Vortex ⌄`)** | Home Feed Header | Switches between `For You` and `Following` feeds |

---

## 🧑‍💻 Building from Source & Backend Setup

### Prerequisites
- [Flutter SDK](https://flutter.dev) (`3.41.3` / Dart `^3.11.1`, stable channel)
- [Android SDK](https://developer.android.com/studio) (API 34+ / Platform-tools)
- [Java Development Kit (JDK)](https://adoptium.net) (Version 17)

### Local Verification Commands
```bash
# 1. Clone the repository
git clone https://github.com/taezeem14/Vortex.git
cd Vortex

# 2. Fetch dependencies
flutter pub get

# 3. Verify static analysis
flutter analyze --no-fatal-infos

# 4. Run automated test suite
flutter test
```

### Supabase Storage & Firestore Rules Setup
1. **Supabase Storage Policy**: Because Vortex uses Firebase Auth for user accounts, execute [`supabase_storage_policy.sql`](supabase_storage_policy.sql) once in your Supabase Dashboard **SQL Editor** to allow public reads and client uploads to the `vortex-media` bucket (uploads automatically fall back to Firebase Storage if unconfigured).
2. **Firestore Security Rules**: Deploy [`firestore.rules`](firestore.rules) to enable the `notes`, `users/{uid}/highlights`, `statuses`, and `reels/{reelId}/comments` collections.

---

## 🤖 CI/CD Automated APK Releases

Vortex builds and ships Android APKs automatically via [`.github/workflows/release.yml`](.github/workflows/release.yml) — no local APK builds needed:
- **Every push to `main`** runs `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, compiles the release APK, and uploads it as a 30-day GitHub Actions artifact.
- **Every `v*` tag push** (e.g., `git tag v1.0.1 && git push origin v1.0.1`) automatically builds and publishes a new **GitHub Release** with `Vortex-<tag>.apk` attached and auto-generated release notes.

---

## 💖 Support the Project (UPI)

Vortex is free, ad-free, and independently crafted with immense care alongside Sine. If Vortex or Sine makes your day better, consider tipping the creator:

<div align="center">

**UPI ID**: `7006616470@fam`  
**Beneficiary**: *Muhammad Taezeem Tariq*  
*Supported across Google Pay, PhonePe, Paytm, BHIM, and FamPay.*

</div>

---

## 👑 Credits & Sister Projects

- **Created & Maintained by**: **Muhammad Taezeem Tariq** ([@taezeem14](https://github.com/taezeem14))
- **Sister Project**: **[⚡ Sine — High-Fidelity Music Streaming](https://github.com/taezeem14/Sine)** — Also built by Muhammad Taezeem Tariq; powers Vortex's music catalog, YouTube/Piped audio stream resolution, and real-time synchronized karaoke lyrics engine.

---

## 📜 Open Source Credits & Attribution (GPL-3.0)

Vortex is proudly built on the Free and Open Source Software (FOSS) ecosystem. In strict adherence to the **GNU General Public License v3.0 (GPL-3.0)** and respective upstream licenses, we gratefully acknowledge:

| Project | Authors / Organization | License | Repository | Role & Contribution |
| :--- | :--- | :--- | :--- | :--- |
| **Sine** | [Muhammad Taezeem Tariq](https://github.com/taezeem14) | **GPL-3.0** | [taezeem14/Sine](https://github.com/taezeem14/Sine) | Sister project by the same author. Provides Vortex's complete YouTube/Piped/iTunes music discovery, stream resolver, cipher solver, and synchronized karaoke lyrics engine. |
| **BetterLyrics** | [boidushya](https://github.com/boidushya) | **GPL-3.0** | [boidushya/better-lyrics](https://github.com/boidushya/better-lyrics) | Inspires the real-time karaoke LRC lyrics renderer, metadata normalization, and word-synced timestamp design inside Sine's lyrics engine. |
| **zemer-cipher** | [ZemerTeam](https://github.com/ZemerTeam) | **GPL-3.0** | [ZemerTeam/zemer-cipher](https://github.com/ZemerTeam/zemer-cipher) | Inspires YouTube signature de-obfuscation and resilient stream extraction fallback. |

### Additional Upstream FOSS Acknowledgments
- **[Team NewPipe](https://github.com/TeamNewPipe/NewPipe)** (GPL-3.0) — Privacy-first YouTube extraction philosophy.
- **[YoutubeExplode](https://github.com/Hexer10/YoutubeExplode)** (LGPL-3.0) — Dart YouTube metadata and stream extraction engine.
- **[just_audio](https://github.com/ryanheise/just_audio)** by Ryan Heise — Smooth cross-platform audio playback engine for Flutter.
- **[LRCLIB](https://lrclib.net/)** — Open crowd-sourced synchronized lyrics database.
- **[Flutter](https://flutter.dev)**, **[Riverpod](https://riverpod.dev)**, **[Firebase](https://firebase.google.com)**, and **[Supabase](https://supabase.com)**.

### ⚖️ License
Vortex is free software released under the **GNU General Public License v3.0 (GPL-3.0)**. You can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation. See [LICENSE](LICENSE) for details.
