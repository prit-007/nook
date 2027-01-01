<div align="center">

<img src="assets/icons/favicon_full.png" alt="Nook — your notes. your device. yours." width="128" height="128" />

# Nook

> **Your notes. Your device. Yours.**

A private, local-first, free-and-open-source note-taking app built with Flutter.

**No account. No cloud. No telemetry. Ever.**

Notes are encrypted at rest on your device, and when you want them on another
one of your devices, they travel **directly over your Wi-Fi** — never through a
server, never through us.

<br />

[![F-Droid](https://img.shields.io/f-droid/v/com.devparadise.nook?style=for-the-badge&logo=f-droid&logoColor=white&label=F-Droid&color=1976D2)](https://f-droid.org/packages/com.devparadise.nook/)
[![Release](https://img.shields.io/github/v/release/prit-007/nook?style=for-the-badge&logo=github&label=Release&color=6338E8)](https://github.com/prit-007/nook/releases/latest)
[![License](https://img.shields.io/badge/License-GPL--3.0-084C35?style=for-the-badge)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows-242032?style=for-the-badge)](#downloads--releases)
[![Flutter](https://img.shields.io/badge/Flutter-3.50.2-02569B?style=for-the-badge&logo=flutter&logoColor=white)](pubspec.yaml)

<br />

<a href="https://f-droid.org/packages/com.devparadise.nook/">
  <img src="https://fdroid.gitlab.io/artwork/badge/get-it-on.png" alt="Get it on F-Droid" height="72" />
</a>

<br />

[Website](https://prit-007.github.io/nook/) • [Downloads](#downloads--releases) • [Releases](https://github.com/prit-007/nook/releases) • [Changelog](CHANGELOG.md) • [Architecture](docs/ARCHITECTURE.md)

</div>

---

<div align="center">

<table>
<tr>
<td><img src="assets/screenshots/01.png" width="140" /></td>
<td><img src="assets/screenshots/02.png" width="140" /></td>
<td><img src="assets/screenshots/03.png" width="140" /></td>
<td><img src="assets/screenshots/04.png" width="140" /></td>
<td><img src="assets/screenshots/05.png" width="140" /></td>
<td><img src="assets/screenshots/06.png" width="140" /></td>
<td><img src="assets/screenshots/07.png" width="140" /></td>
<td><img src="assets/screenshots/08.png" width="140" /></td>
<td><img src="assets/screenshots/09.png" width="140" /></td>
<td><img src="assets/screenshots/10.png" width="140" /></td>
</tr>
</table>

</div>

---

## What is Nook?

Nook is a note-taking app built around one simple belief:

> **Your notes belong to you — not to a service.**

Every big note app makes you trade data ownership for good design. Google Keep
and Apple Notes are lovely but cloud-tied and closed. Nook refuses that
tradeoff:

- **Local-first, not local-only-as-an-afterthought.** It works fully offline
  forever. There is no sign-in screen, no account, no "continue to use in a
  browser."
- **Sync is a feature you opt into** — direct, peer-to-peer, over nearby Wi-Fi.
  Your notes beam from one of *your* devices to another, byte-for-byte, with no
  relay in between.
- **Free software with teeth.** Nook is GPL-3.0. Anyone can read it, change it,
  and build on it. Nobody can take it closed.

## The motto

> **_Your notes. Your device. Yours._**

Three clauses, three promises:

1. **Your notes** — the content is yours: full-text search, checklists, doodles,
   per-note theming. We help you make more of them, not lock them away.
2. **Your device** — the home is yours: encrypted SQLite on-device, keys in the
   platform keystore, biometric gate. Nothing leaves unless you say so.
3. **Yours** — the future is yours: GPL-3.0, every byte of source readable,
   every path open to fork, extend, and reuse.

## Status

🚧 **v1.2.0** — Encrypted local-first notes, five Jetpack Glance + Canvas
home-screen widgets (Poster, Capture Dock, Reminders, Shelf, Today), collapsible
toggle lists, dynamic masonry card sizing, floating Quick Capture
(`QuickCaptureActivity`, app shortcuts, Quick Settings tile, Android share
target), a live mockups gallery with in-app widget pinning, voice memos with
live waveform, exact-alarm reminders with Done/Snooze actions, libp2p/UDX peer
sync, soft-delete Bin, vault export/import, in-app log viewer, and
Windows/Linux installers.

> ⚠️ **Sync is still in testing/development.** The loopback transport and
> orchestrator tests are green, but physical-device sync has not yet been
> validated on real hardware, and mDNS discovery is unproven on some Android
> stacks. Do not rely on sync for anything you cannot afford to lose.

Current `pubspec.yaml` version: **1.2.0+25**. See
[`docs/IMPLEMENTATION-CHECKLIST.md`](docs/IMPLEMENTATION-CHECKLIST.md).

## Features

| Area | What you get |
|---|---|
| **Notes** | Create, edit, delete, pin, lock, color, cover images |
| **Organization** | Notebooks, tags, multi-tag filtering, FTS5 full-text search |
| **Checklists** | Toggle items, drag-to-reorder, progress bar |
| **Doodles** | Freehand drawing via `perfect_freehand`, saved as attachments |
| **Editor** | Block-based rich editing with the AppFlowy editor |
| **Theming** | Curated 12-seed Material 3 schemes + per-note color overrides, light/dark/system |
| **Security** | SQLCipher encryption, biometric gate, per-note lock, screenshot blocking |
| **Trash** | Soft-delete Bin with restore + empty bin; 30-day auto-purge on cold start |
| **Sync** | libp2p over UDX device-to-device sync: discovery, pairing, transfer, conflict resolution, history *(in testing)* |
| **Export** | `.nook` vault bundle (notes + markdown sidecar + attachments) + per-note PNG share |
| **Branding** | Adaptive launcher icons on all platforms (`flutter_launcher_icons`), Linux window icon |
| **CI** | GitHub Actions: format, analyze, test, Android/Windows/macOS/Linux/iOS artifacts + GitHub releases |

## Downloads & releases

<div align="center">

<a href="https://f-droid.org/packages/com.devparadise.nook/">
  <img src="https://fdroid.gitlab.io/artwork/badge/get-it-on.png" alt="Get it on F-Droid" height="68" />
</a>

<p><strong>Recommended for Android:</strong> install <a href="https://f-droid.org/packages/com.devparadise.nook/"><code>com.devparadise.nook</code> on F-Droid</a> for reproducible builds verified against upstream signatures and automatic updates.</p>

</div>

Direct signed binaries (and desktop/mobile bundles) are published on every tagged
release via GitHub Actions on the
[releases page](https://github.com/prit-007/nook/releases). You can also use
the in-app update checker (**Settings → About → Check for Updates**).

### All platforms (`v1.2.0`)

| Platform | Variant / ABI | Download | Notes |
|---|---|---|---|
| **Android** | **F-Droid** (`com.devparadise.nook`) | [Get it on F-Droid](https://f-droid.org/packages/com.devparadise.nook/) | Reproducible build, auto-updates |
| **Android** | `arm64-v8a` (64-bit ARM, recommended) | [`app-arm64-v8a-release.apk`](https://github.com/prit-007/nook/releases/download/v1.2.0/app-arm64-v8a-release.apk) | Signed split-ABI APK |
| **Android** | `armeabi-v7a` (32-bit ARM) | [`app-armeabi-v7a-release.apk`](https://github.com/prit-007/nook/releases/download/v1.2.0/app-armeabi-v7a-release.apk) | Signed split-ABI APK |
| **Android** | `x86_64` (x86_64 tablets / emulators) | [`app-x86_64-release.apk`](https://github.com/prit-007/nook/releases/download/v1.2.0/app-x86_64-release.apk) | Signed split-ABI APK |
| **Android** | Universal (all ABIs) | [`app-release.apk`](https://github.com/prit-007/nook/releases/download/v1.2.0/app-release.apk) | Single signed APK for any Android device |
| **Windows** | Installer (`.exe`) | [`nook_setup_1.2.0.exe`](https://github.com/prit-007/nook/releases/download/v1.2.0/nook_setup_1.2.0.exe) | Inno Setup per-user wizard (no admin) |
| **Windows** | Portable (`.zip`) | [`nook-windows-v1.2.0.zip`](https://github.com/prit-007/nook/releases/download/v1.2.0/nook-windows-v1.2.0.zip) | Extract and run, no installer needed |
| **Linux** | Release bundle (`.tar.gz`) | [`nook-linux-v1.2.0.tar.gz`](https://github.com/prit-007/nook/releases/download/v1.2.0/nook-linux-v1.2.0.tar.gz) | Needs `libsecret` + GStreamer runtime |
| **macOS** | `.app` archive (`.zip`) | [`nook-macos-v1.2.0.zip`](https://github.com/prit-007/nook/releases/download/v1.2.0/nook-macos-v1.2.0.zip) | Unsigned build (self-sign or allow locally) |
| **iOS** | `Runner.app` (`.zip`) | [`nook-ios-v1.2.0.zip`](https://github.com/prit-007/nook/releases/download/v1.2.0/nook-ios-v1.2.0.zip) | Unsigned build (requires own signing) |
| **Checksums** | SHA-256 verification | [`SHA256SUMS.txt`](https://github.com/prit-007/nook/releases/download/v1.2.0/SHA256SUMS.txt) | Verify release artifact integrity |

> **Prefer building from source?** See [Build a release APK](#build-a-release-apk),
> [Build the Windows installer](#build-the-windows-installer), or [Run it](#run-it).

## Privacy & security model

- **Encrypted at rest.** The DB is SQLCipher, keyed from the platform keystore
  (`flutter_secure_storage`). The key is never hardcoded and never sent anywhere.
- **Biometric gate.** The database is opened only after fingerprint/Face unlock.
- **Peer-to-peer sync.** A short pairing code is verified *on both devices*
  before any note crosses the wire. Transfers are framed with a SHA-256 checksum
  verified before deserialization, over a Noise-encrypted libp2p link.
- **No analytics. No crash reporters. No ads.** Nook phones nothing home.

## Getting started as a user

### System requirements

- Flutter **3.50.2** (stable channel) and Dart `3.14.2` (`>=3.6.0 <4.0.0`)
- A device or emulator (Android, iOS, macOS, Linux, Windows, or Web)
- Linux desktop builds need the system package `libsecret-1-dev`
  (`sudo apt-get install -y libsecret-1-dev`); the Windows installer build
  needs the [Inno Setup compiler](https://jrsoftware.org/isdl.php) on PATH.

### Run it

```bash
flutter pub get
dart run build_runner build
flutter run
```

> **Note for library users:** upstream gaps are patched by this repo —
> `appflowy_editor 6.2.0` (`keyboard_height_plugin` SDK,
> `TextInputClient.onFocusReceived`, and the mobile `/` slash command) and
> `talker_flutter` (ListTile ink-splash background). The patches are applied
> automatically by `android/settings.gradle.kts`, `tool/patch_appflowy_editor.dart`
> and `tool/patch_talker_flutter.dart` — **do not skip the two
> `dart run tool/patch_*.dart` steps** after `flutter pub get`.
> Details in [`CONTRIBUTING.md`](CONTRIBUTING.md).

### Build a release APK

```bash
flutter build apk --release
# artifact: build/app/outputs/flutter-apk/app-release.apk
```

### Build the Windows installer

```bash
flutter build windows --release   # Windows host (Inno Setup required)
dart run tool/build_installer.dart
# artifact: build/installers/nook_setup_<version>.exe
```

`tool/build_installer.dart` generates an Inno Setup script and compiles it with
`iscc` into a modern wizard that installs under `{localappdata}` (no admin
required), with a Start Menu entry and an opt-in desktop shortcut. See
[`docs/adr/0010-windows-installer.md`](docs/adr/0010-windows-installer.md).

## Developing Nook

New here? Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first — it covers the dev
loop, code generation, test commands, and contribution workflow.

Quick orientation while you're here:

```text
lib/
├── core/       app shell, router, theme, providers, platform bridges
├── data/       Drift schema + repositories (notes, tags, attachments, sync log)
├── features/   feature UIs: home, editor, doodle, sync_ui, security, settings…
├── sync/       libp2p/UDX transport, mDNS discovery, protocol, orchestrator
└── main.dart   entry point
```

A full walkthrough of every layer and the sync wire protocol lives in
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

### Test

```bash
flutter test                              # everything (CI skips the `network` tag)
flutter test -x network                   # hermetic suite, no multicast
flutter test test/sync                    # sync protocol, resolver, orchestrator, transports
flutter test test/sync/libp2p_transport_test.dart   # loopback UDX transport (no mDNS)
flutter test test/sync/tcp_transport_integration_test.dart   # legacy loopback TCP
```

## Tech stack

| Layer | Choice | Why |
|---|---|---|
| Framework | Flutter (stable) + Dart | one codebase → all platforms |
| State / routing | Riverpod + go_router | reactive, standard, deep-link ready |
| Storage | Drift + SQLCipher | type-safe relational ORM, encrypted at rest |
| Editor | AppFlowy Editor | block node-tree document model |
| Doodle | `perfect_freehand` | smooth freehand strokes |
| Discovery/sync | libp2p over UDX (`dart_libp2p`) + own `_syncnotenet._udp` mDNS fork | zero-server, LAN-only, Noise-encrypted transfer |
| Serialization | CBOR + SHA-256 | compact, portable, checksummed |
| Security | `local_auth`, `flutter_secure_storage` | biometric gate + keystore keys |
| Icons | Hugeicons (stroke-rounded) | luxury editorial iconography, 5,100+ free icons |
| License | GPL-3.0 | freedom from downstream enclosure |

## Documentation

Everything lives in `docs/` and `ADR`/decision records in `docs/adr/`.

| Doc | What it is |
|---|---|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | **Start here.** Current codebase map: layers, sync protocol, editor patches |
| [`docs/SYNC-LIBP2P-TRANSPORT.md`](docs/SYNC-LIBP2P-TRANSPORT.md) | The libp2p/UDX sync transport: wire envelope, lifecycle, discovery, identity, outcomes |
| [`docs/notes-app-masterplan.md`](docs/notes-app-masterplan.md) | Product vision, positioning, roadmap |
| [`docs/notes-app-detailed-plan.md`](docs/notes-app-detailed-plan.md) | Schema, architecture, protocol races, testing strategy |
| [`docs/notes-app-part3-editor-routes-libraries.md`](docs/notes-app-part3-editor-routes-libraries.md) | Editor internals + full route map |
| [`docs/IMPLEMENTATION-CHECKLIST.md`](docs/IMPLEMENTATION-CHECKLIST.md) | Task-by-task build tracker across all phases |
| [`docs/adr/`](docs/adr/) | Architecture decision records |
| [`CHANGELOG.md`](CHANGELOG.md) | Keep-a-Changelog release history |

## Contributing

Nook is free software — the whole point is that people like you can help build
it or use it for your own good. Contributions of every size are welcome: docs,
bug reports, UI polish, tests, features.

Please read [`CONTRIBUTING.md`](CONTRIBUTING.md) and our
[`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) first.

Quick links:

- [Report a bug](https://github.com/prit-007/nook/issues) · [Submit a PR](https://github.com/prit-007/nook/pulls)
- **Good first issues:** anything tagged with sync, docs, or polish.

## License

Nook is free software: you can redistribute it and/or modify it under the terms
of the **GNU General Public License, version 3** (or, at your option, any later
version), as published by the Free Software Foundation. See [`LICENSE`](LICENSE)
for the full text.

> Your notes. Your device. Yours.