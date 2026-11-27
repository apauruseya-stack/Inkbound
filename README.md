<div align="center">

<img src="assets/icon/app_icon.png" width="120" alt="Inkbound logo" />

# Inkbound

**A modern, local-first reader for novels, light novels, and comics on Android.**  
Novels & comics. Read & listen offline. Local only. Yours.

Read and listen from your own sources with zero tracking. No account. No cloud. Your library, bookmarks, history, and reading progress stay safely on your device.

<br/>

[![Latest release](https://img.shields.io/github/v/release/apauruseya-stack/Inkbound?display_name=tag&style=for-the-badge&color=FF4D57)](https://github.com/apauruseya-stack/Inkbound/releases/latest)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-FF4D57?style=for-the-badge)](LICENSE)
![Platform](https://img.shields.io/badge/platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)

### [⬇️ Download the latest APK (v4.2.4)](https://github.com/apauruseya-stack/Inkbound/releases/latest)

Android **7.0 (API 24)+** · **75.5 MB** · **arm64-v8a / armeabi-v7a**

</div>

---

## 📱 App Showcase

<p align="center">
  <img src=".github/screenshots/home.png" width="31%" alt="Home: Continue reading shelf and installed novel & comic sources" />
  <img src=".github/screenshots/search.png" width="31%" alt="Search: Multi-source search across novels, webtoons, and comics" />
  <img src=".github/screenshots/detail.png" width="31%" alt="Detail: Synopsis, genres, chapter list, and audio player action" />
</p>
<p align="center">
  <em><strong>Home Shelf</strong> · <strong>Multi-Source Search</strong> · <strong>Detail &amp; Chapters</strong></em>
</p>

<p align="center">
  <img src=".github/screenshots/reader.png" width="31%" alt="Reader: Clean typography, editorial themes, and dimmed read lines" />
  <img src=".github/screenshots/audiobook-player.png" width="31%" alt="Audiobook Player: Waveform progress ring, cover art, and transport controls" />
  <img src=".github/screenshots/lyrics-player.png" width="31%" alt="Transcript: Per-sentence synchronized read-along narration" />
</p>
<p align="center">
  <em><strong>Distraction-Free Reader</strong> · <strong>Audiobook Player</strong> · <strong>Read-Along Transcript</strong></em>
</p>

<p align="center">
  <img src=".github/screenshots/my-list.png" width="31%" alt="My List: Custom reading collections, bookmarks, and offline downloads" />
</p>
<p align="center">
  <em><strong>My List &amp; Library Collections</strong></em>
</p>

---

## ✨ Highlights

- **Novels & Comics in One App** — Seamlessly read web novels, light novels, and comics / manhwa webtoon strips. Choose continuous vertical scrolling or paged view with full zoom and fit controls.
- **Read Aloud with Per-Sentence Highlighting** — Integrated local TTS highlights each sentence as it speaks. Tap any sentence to jump the voice right to it.
- **Audiobook Player & Live Transcript** — Enjoy an audiobook-grade playback interface with a segmented circular progress ring, cover art, chapter hopping, and a synchronized transcript / lyrics view.
- **Bedtime Autoplay Check** — Netflix-style "Are you still reading?" safety pause during late hours (12:30 AM – 7:00 AM) so audiobooks don't play through the night if you fall asleep.
- **Editorial Typography & Dimmed Read Lines** — 4 bespoke editorial reading themes (Apple-Inspired Premium, Bold Editorial Serif, Luxury Cinematic, and Unique Fusion) with gentle dimming for previously read sentences to guide your eyes effortlessly.
- **Smart Text Cleanup** — Built-in regex and literal cleaning strips ads, donation pitches, Patreon/Discord plugs, and translation footnotes from both the visual page and spoken narration. Long-press any sentence to hide it globally.
- **Local-First & Offline** — No accounts, no telemetry, and no external servers. Download chapters and comic pages for seamless offline reading anywhere.

---

## 🎧 How Narration Works

Everything the reader displays and speaks stems from a single segmented text model — keeping the voice and visual highlight perfectly in sync.

1. **Sentence Segmentation** — Chapters are segmented into clean sentences, ensuring highlights and speech cues are natural and legible.
2. **Synchronized Alignment** — Each sentence maps to its exact text offset, centering the current line smoothly as audio progresses.
3. **Natural Engine Control** — Customize voice engine, language, pitch, speech rate, and speech gaps to match your listening preference.
4. **Interactive Read-Along** — Follow along in the dedicated transcript view; tap any line to redirect the narrator instantly.

---

## 📖 Comic & Manga Reader

- **Webtoon & Strip Mode** — Optimized vertical scrolling with seamless strip joins for manhwa and webcomics.
- **Paged Mode** — Traditional left-to-right or right-to-left comic page flipping.
- **High-Performance Image Caching** — Fast multi-threaded decoding and disk caching for smooth, stutter-free reading.

---

## 🧹 Text Cleanup & Narration Filtering

Real-world web chapters and novel sources often bundle promotional noise. Inkbound strips them before you see or hear them:

- **Built-in Filters** — Automatically detect and excise Patreon URLs, Discord links, sponsor requests, and translator watermarks.
- **Speech-Safe Cleaning** — Strips ASCII dividers, decorative asterisks, and punctuation chains so the TTS voice never stumbles over symbol spam.
- **User Custom Rules** — Add custom exact phrases or patterns to strip unwanted text across any chapter.

---

## 📦 Install

1. Download the APK from the [Releases page](https://github.com/apauruseya-stack/Inkbound/releases/latest).
2. Open it on your phone and approve installation from your browser or file manager if prompted.
3. On first launch, the app seeds its source index so you have a rich catalog of novel and comic sources immediately.

**Verify the download (optional).** Releases are signed. The signing certificate SHA-256 fingerprint is:

```
831ef2fefd7021f36f1be3e2d767aa0dcb960c1b9519346bc04413c3e564c0c8
```

---

## 🛠 Build from Source

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3.x) and the Android SDK toolchain.

```bash
git clone https://github.com/apauruseya-stack/Inkbound.git
cd Inkbound
flutter pub get
flutter run                  # Run debug build on a connected device
flutter build apk --release  # Output at build/app/outputs/flutter-apk/app-release.apk
```

**Tech Stack:**
- **Framework:** Flutter & Dart
- **Storage:** [Hive](https://pub.dev/packages/hive) for local-first persistence
- **Narration:** Native Android Kotlin `MethodChannel` TTS engine with foreground audio service
- **Sources:** JavaScript & Mihon extension compatibility runtime

---

## 📜 License

[GNU GPL-3.0](LICENSE). Copyright © 2026 Inkbound contributors.
