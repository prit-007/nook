# Changelog

All notable changes to Nook are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2027-01-01

### Android Home-Screen Widgets (Jetpack Glance + Canvas)
- **Redesigned widget architecture:** Replaced the 3 legacy RemoteViews XML widgets with 5 Jetpack Glance + Canvas home-screen widgets powered by an encrypted-at-rest (`AndroidKeyStore` AES-256-GCM) snapshot published over `MethodChannel('com.nook/widget_snapshot')`, with strict redaction of locked notes.
- **Poster (`NookPosterWidget`):** Seed-colored poster card with `-6°` tilted doodle sticker, warm Playfair Display / cool Inter typography matching `isNoteWarm`, per-instance Compose configuration (`NookPosterConfigActivity`), `"Next"` cycling, and `Editorial`, `Sticker`, `Minimal`, and `Ink (AMOLED)` styles.
- **Capture Dock (`NookCaptureDockWidget`):** `4×1` / `5×1` seed-tinted action dock for Note, Task, Sketch, Voice, and Reminder (labels auto-hide below `240dp`).
- **Reminders (`NookRemindersWidget`):** Playfair Display day header, Canvas countdown rings, and `AlarmManager` exact-alarm refresh scheduling.
- **Shelf (`NookShelfWidget`) & Today (`NookTodayWidget`):** `2×2` notebook cover mosaic (`nook://notebook/<id>` deep links) and a time-of-day greeting with a 7-day accent activity bar strip.
- **Widgets Gallery:** Added interactive visual mockups and one-tap pinning for Shelf and Today alongside Poster, Capture Dock, and Reminders.

### Features
- **Collapsible / Toggle Lists (#112):** Collapsible blocks now render nested child blocks when expanded and collapse into a child-count badge pill when collapsed; added the `>> ` character shortcut, `'Toggle list'` in the mobile blocks menu, and `'Collapsible section'` in the `/` slash menu.
- **Dynamic Masonry Card Height & Card Size Presets (#115):** Removed fixed-height card constraints across Home, Notebook detail, Tag detail, and Search so short notes shrink-wrap and longer notes expand naturally, and added **Card size** (`Small` / `Medium` / `Large`) presets in `HomeViewOptionsSheet` with `SharedPreferences` persistence.

### Bug Fixes
- **No duplicate title in note card previews (#114):** Added `noteBodyPreview()` to strip the duplicated leading title line from `Note.plainText` across `NoteCard`, `NoteMinimalCard`, `NoteBannerCard`, and `ArchiveScreen`.
- **Persist Notebooks layout preference (#111):** Saved and restored `NotebookViewMode` (`grid` / `list` / `drillDown`) in `SharedPreferences` (`nook_notebooks_view_mode`) across tab switches and app restarts.

## [1.1.3] - 2026-12-27

### Bug Fixes
- **Smooth doodle canvas pinch-to-zoom (#106):** Fixed exponential scale compounding per move event and `localPosition` feedback oscillation inside `Transform.scale` by tracking multi-touch focal/distance deltas in unscaled global coordinates and applying cumulative pinch ratios linearly against the gesture's starting `_pinchBaseScale`.
- **Editor keyboard inset scrolling (#108):** Added dynamic mobile editor footer padding (`viewInsetsBottom + 80`) and automatic cursor visibility scrolling when the soft keyboard opens, plus `resizeToAvoidBottomInset: true` for checklists.
- **Mobile selection Cut/Copy/Paste/Select all popup (#109):** Wrapped the mobile editor in `MobileFloatingToolbar` with `AdaptiveTextSelectionToolbar.buttonItems` wired to `cutCommand`, `copyCommand`, `pasteCommand`, and `selectAllCommand`.

## [1.1.2] - 2026-12-20

### Desktop, Landscape & Navigation
- **Added `/archive` route:** Registered `/archive` inside `ShellRoute` and updated Settings to navigate via `context.push('/archive')` so Archive works from the 3-pane desktop sidebar and wide rail.
- **Complete 3-pane desktop sidebar:** Added **Settings**, **Reminders**, **Nearby Sync**, and a **View Tags** header action to `DesktopNavigationSidebar` so every section is reachable from the 3-pane view.
- **Wide / landscape / foldable `NavigationRail`:** Added quick-access **Nearby Sync**, **Archive**, and **Bin / Trash** buttons in `_WideShell` and aligned active tab highlighting across `/archive`, `/reminders`, `/tasks`, `/sync`, and `/trash`.
- **Safe back navigation & desktop width constraints:** Added `SafeBackButton` (falls back to `context.go` when `canPop()` is false) and `DesktopConstrainedBody` across `/tasks`, `/locked`, `/home/search`, `/archive`, `/trash`, `/reminders`, `/sync/history`, `/tags/:id`, `/note/:id`, `/settings`, and all `/settings/*` sub-screens.

### Android Build
- **Split-ABI `versionCode` fix for Flutter 3.50+:** Migrated `android/app/build.gradle.kts` from `applicationVariants.configureEach` to `androidComponents.onVariants` so per-ABI APKs emit `231` / `232` / `233` (`base * 10 + offset`) instead of `10xxx`.

## [1.1.1] - 2026-12-20

### Editor & Checklist UX
- **Fixed bottom toolbar menu collapse (`MobileToolbarV2`):** Patched keyboard height caching so Blocks, Text Styling, and Color Picker menus stay open at full height instead of collapsing to 0 on Android.
- **Whole-tile checklist dragging & polish:** Active checklist tiles can now be dragged from anywhere via long-press (`ReorderableDelayedDragStartListener`) in addition to the drag handle, with elevated drag feedback, refined borders, larger checkbox tap targets, and a clearer empty state.
- **Note editor visual polish:** Improved contrast, borders, and spacing on the floating glass app bar, mobile toolbar, and block picker grid.

### F-Droid, Permissions & Privacy
- **Minimized Android permissions:** Removed plugin-injected `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, `READ_EXTERNAL_STORAGE`, and `WRITE_EXTERNAL_STORAGE` permissions from the merged manifest (Nook uses Android's system Photo Picker and SAF).
- **Encryption-at-rest indicator:** Added an **Encrypted at Rest** status card in **Settings → Security** showing SQLCipher AES-256 and keystore / Vault Password wrapping status.
- **Fastlane metadata:** Added `icon.png`, split-ABI changelogs, and updated `full_description.txt` to document Voice Memos, Reminders, Widgets, Quick Capture, Vault Password, and Bulk Export.
- **Toolchain & widget fixes:** Upgraded to Flutter 3.50.2 / Dart 3.14.2 (`freezed ^4.0.1`, `drift ^2.35.0`) and verified home-screen widget & Quick Capture reliability.

## [1.1.0] - 2026-12-07

### Home-Screen Widgets & One-Tap Capture
- **Read-only scrollable note widget (`NookWidgetProvider` + `NookWidgetService`):** Displays a user-selected note (headings, paragraphs, checklists, images, and doodle thumbnails via `WidgetNotePreviewBuilder`) with one-tap capture buttons and an **Open** button (`nook://note/<id>` / `nook://capture?type=...`).
- **Material You widget (Android 12+):** Dynamic-colour palette via `values-v31` / `values-night-v31`, per-widget note selection, tappable rows that open the note in the app, a responsive layout and a themed configuration picker.
- **Quick Capture Strip widget (`NookQuickCaptureWidgetProvider`):** A home-screen strip for capturing a thought, task, sketch, voice memo or reminder without opening the app.
- **Upcoming Reminders widget (`NookRemindersWidgetProvider` + `NookRemindersWidgetService`):** Scrollable list of the next scheduled reminders, backed by the reminder repository.
- **Live mockups gallery & in-app pinning (`widgets_gallery_screen.dart`):** Browse interactive mockups of every widget and pin them to the home screen from inside Nook.
- **Native widget configuration (`NookWidgetConfigActivity`):** Lets users pick which non-locked note to pin to each widget instance from a live index (`HomeWidgetKeys.noteIndex`).
- **Floating Quick Capture overlay (`QuickCaptureActivity` + `QuickCaptureApp`):** Translucent capture card reachable from the home widget, 5 launcher shortcuts (`nook_shortcuts.xml`), and the Android Quick Settings tile (`NookQuickTileService`), respecting `VaultDbGateScreen` when DEK wrapping is enabled.
- **Android share target & deep links (`MainActivity.kt` + `AndroidIntentService`):** Accepts `SEND` / `SEND_MULTIPLE` text and media shares directly into new Nook notes, and consumes `HomeWidgetService.getInitialLaunchUri()` / `widgetClicks` in `NookApp`.
- **Widget & capture test suite:** Added `widget_contract_test.dart` (Dart ↔ Kotlin payload contract), `widget_structure_test.dart` (native layout/manifest structure and data contract) and `home_widget_preview_test.dart` (visual expectations of the widget card in light and dark mode).

### Voice Notes, Reminders & Portability
- **Voice memo recording & playback:** Added `VoiceMemoRecorder` (`record`) and `VoiceMemoPlayer` (`audioplayers`), `AttachmentType.audio` with `durationMs`, Audio Memo mode in `VoiceCaptureSheet`, and live amplitude bars in `ListeningWaveform`.
- **Exact alarms & notification actions:** Enabled `RECEIVE_BOOT_COMPLETED` and `flutter_local_notifications` boot receivers, upgraded `LocalReminderScheduler` to `exactAllowWhileIdle` when permitted, and wired `Done` and `Snooze 15m` notification actions to `ReminderRepository.handleNotificationAction`.
- **Drafts, plain-text export & offline mode (Schema v13):** Added local-only `Drafts` table (`DraftRepository`) for quick-capture auto-save/restore, `BulkExportFormat.plainText` (`.txt`) export, `UpdateChecker(offlineMode: true)` guard, updated Privacy copy, and `NookColors.typePastel` per-type pastel tokens.
- **Bug fixes:** Added missing `RECORD_AUDIO` manifest declaration for opt-in voice capture, wired dead widget launch URIs, made schema v13 migrations idempotent, and corrected `docs/IMPLEMENTATION-PLAN.md` status accuracy.
- **Widget & capture fixes:** Aligned the native widget contract with the published Dart payload (the scrollable body stayed empty because the block map key did not match), made the widget's **Sketch** and **Voice** buttons functional (inline voice-memo recording, doodle hand-off to the editor), routed plain `nook://` deep links into the app, required biometric unlock before the floating capture card can write, and skipped re-rendering widget blocks when no note changed.
- **Linux build:** Voice-memo playback uses `audioplayers`, so Linux desktop builds now require the GStreamer development packages (`libgstreamer1.0-dev`, `libgstreamer-plugins-base1.0-dev`); CI installs them automatically.

## [1.0.0] - 2026-11-28

### Release Hardening & Security (Phases 1–2)
- **Argon2id vault password wrapping & persistent PIN lockout:** `VaultPasswordProvider` uses `argon2idHash` / `kdfVerify` with `DekManager` key wrapping; `PinProvider` persists failed attempts and lockout timestamps across cold starts.
- **Lossless encrypted backup & cross-platform media recovery:** `.nookbackup` archives export and restore notes, checklists, notebooks, tags, attachments, doodle thumbnails, reminders, templates, note revisions, and note links, rewriting Windows (`\`) and POSIX (`/`) media paths to the target device's local storage via `rewriteMediaPaths`.
- **Locked-note privacy & offline-first defaults:** Excluded locked notes from sync packing, link indexes, and backlinks by default; gated automatic update checks behind opt-in (`update_auto_check_enabled`, default `false`); added atomic `.tmp` + `rename` writes to folder mirroring.

### Sync v2 & Schema v12 (Phase 3)
- **Schema v12:** Added `note_tags.deleted` / `deletedAt` and `notes.hlc` / `notebooks.hlc` with verified v8/v9/v10 → v12 migrations.
- **Protocol v2 & convergence:** Added `docs/SYNC_PROTOCOL_V2.md`, `MergeResolver.syncFieldMatrix`, tombstone non-resurrection, resumable SHA-256 payload chunking, key-bound pairing codes (`SyncCipher.deriveKeyBoundPairingCode`), and encrypted folder sync snapshots.

### UI/UX, Navigation & Personalization (Phases 4–5)
- **Cross-note Open Tasks (`/tasks`) & Unlinked Mentions:** Added `TasksScreen` (`/tasks`) wired into router, command palette, settings, and desktop sidebar; surfaced unlinked mentions in `BacklinksPanel`; wired structured search filters (`tag:`, `in:`, `is:`, `before:`, `after:`) in `SearchScreen`; added `DoodleStrokesCodec.toSvg`.
- **Material 3 Expressive & Living Vault UI:** Added `SquircleBorder`, `CloverBorder`, `AnimatedSquircle`, gliding squircle dock indicator, `SelectionActionDock`, `PaperSurface` textures, `AtmosphereTheme` presets (`standard`, `warmSepia`, `eInk`, `blueprint`, `chalkboard`), `ChecklistProgressRing`, interactive `BacklinkGraphView`, `SyncRadarWidget`, `VaultActivityHeatmap`, `QuickScratchpad`, `VaultGreetingBanner`, `NookStatusPill`, `SmartEmptyPrompt`, and `ReadingProgressBar`.
- **Note-Type Presets & Voice Enhancements:** Added `NoteTypePresetStore`, `NoteTypeMorphSelector`, `NoteCreationSheet`, `OfflineVoiceModelManager` settings sheet (`OfflineVoiceModelsSheet`), and `ListeningWaveform` + locale/append controls in `VoiceCaptureSheet`.
- **Onboarding & Page Transitions:** Added live `AnimatedTheme` seed continuity and `Hero` squircle emblem to `OnboardingScreen`, plus outgoing spatial parallax, `ContainerTransform` corner morph, and `disableAnimations` accessibility support in `EditorialPageTransitions`.

### Release & FOSS Compliance (Phase 6)
- **F-Droid & SBOM:** Added `docs/RELEASE-CHECKLIST.md`, `docs/THREAT-MODEL.md`, `docs/PATCH-INVENTORY.md`, `docs/THIRD_PARTY_NOTICES.md`, `docs/PHASE5-FEATURE-MATRIX.md`, `tool/generate_sbom.dart` (CycloneDX SBOM), and `tool/licence_audit.dart` (263 packages verified, 0 proprietary/tracking dependencies).

## [0.9.7] - 2026-11-26

### Trust & Correctness (Phase 11, Issues #46 & #57)
- **Vault password DB-key wrapping (C2)** (issue #57): Enabling a vault password
  now wraps the SQLCipher database encryption key (DEK) with an AES-256-GCM
  key derived via PBKDF2-HMAC-SHA256 (`DekManager`) and deletes the unwrapped
  key from platform secure storage. Cold-start launches gate DB opening behind
  `VaultDbGateScreen` with optional 24-word BIP-39 recovery key fallback.
- **24-word recovery key verification**: Replaced simple checkbox with a 3-random-word
  verification challenge before confirming key backup, automated 60-second clipboard
  clearing, and active `FLAG_SECURE` protection preventing screenshot snooping while
  mnemonic words are visible.
- **Voice FOSS positioning**: Removed install-time `RECORD_AUDIO` permission from the
  main manifest; added a one-time privacy disclosure dialog mentioning offline speech
  engines like Marmalade STT; voice feature is disabled by default behind Settings toggle;
  and added compile-time F-Droid flag (`NOOK_FDROID`).

### Productivity & Features (Phase 13 & 14, Issue #62)
- **Archive feature**: Drift schema bumped to v10 adding `archived` column to notes,
  multi-step migration, `ArchiveScreen` for indefinitely preserved notes, completely
  disentangled from the 30-day auto-purged Bin/Trash.
- **Editor "Saved" indicator**: Added persistent, quiet "Saved" and "Saving..." indicator
  tied to `EditorAutosaveController.statusVersion` without displacing the note date header.
- **Note typography styles**: Added explicit `NoteFontStyle` (`auto`, `sans`, `serif`,
  `mono`) selectable per note in `NoteOptionsSheet`.
- **Doodle enhancements**: Tapered stroke ends via `StrokeEndOptions` and cached
  canvas layer rendering via `bakedPicture`.
- **PDF export** (issue #62): Added `renderNotePdf` (`pdf` package) supporting
  rich text, checklists, images, and doodle thumbnails. Available via single-note
  **Share as PDF** and **Settings → Storage → Export all notes → PDF** (`.zip`).
- **`[[wiki]]` link autocomplete** (issue #62): Typing `[[` in the editor surfaces
  a live inline `WikiLinkAutocomplete` suggestion bar inserting `nook://note/<id>` links.
- **Configurable Bin retention** (issue #62): Added **Bin auto-purge retention**
  in **Settings → Storage** (`7`, `14`, `30` default, `60`, `90` days, or `Never`).
- **Home screen widgets** (issue #62): Added `HomeWidgetService` (`home_widget`)
  and Android `NookWidgetProvider` syncing pinned notes and `nook://capture` quick capture.
- **FOSS OCR scan-to-note** (issue #62): Added `LocalFossOcrService` and
  `OcrScanSheet` in editor slash menu via system `tesseract` CLI (zero proprietary Play Services).
- **Flutter Web companion** (issue #62): Added `WebCompanionApp` for local read-only
  browsing and PDF/Markdown export.
- **Performance benchmarks & quality gate**: Benchmarked 500 and 2,000 note insertions
  and FTS searches; added 200% text scale accessibility tests for `NookHeroSliver` and cards.

## [0.9.6] - 2026-11-03

### Doodle & Shape Assist (Samsung Notes-Caliber)
- **Multi-candidate geometric recognizer**:
  - Cardinal & 45° angle snapping: snaps straight lines within ±6° of 0°, 45°, 90°, 135°, 180°, 225°, 270°, 315° to exact axes.
  - Arrow tip detection: isolates arrow shaft from angled arrowhead barbs across all directions.
  - Rectangles and squares: recognizes arbitrary rotated rectangles and snaps aspect ratios $\ge 0.82$ to perfect squares.
  - Triangles: recognizes equilateral and isosceles triangles and snaps vertex coordinates.
  - 5-point stars: detects star doodles via 72° sector peak identification.
  - Closed polygon seam joining: calls `path.close()` on snapped closed shapes (`rectangle`, `oval`, `triangle`, `star`) to produce clean, rounded vertex seams without open corner gaps.
- **Eraser ring cursor preview**: Displays a real-time circular ring matching the eraser radius following active finger/stylus touch.
- **Auto-extending paper**: Automatically extends canvas height by +0.5x when drawing approaches within 120px of the canvas bottom edge.
- **Unsaved canvas protection**: Added `PopScope` dialog ("Unsaved Doodle" → "Keep Drawing", "Discard", "Save & Exit") on back gesture or Close button when unsaved strokes exist, preventing accidental data loss while allowing clean empty canvases to exit immediately.
- **Animations & tactile haptics**: Shape suggestion badge animates in with `Curves.easeOutBack` spring pop; integrated `HapticFeedback` across hold-to-snap, auto-extension, manual extend button, and undo revert.

### Search & Discovery
- **Quick filter chips**: Added "Checklists", "Doodles", and "Pinned" quick filter chips with active container highlight styling that perform true category database-backed query filtering across both empty and populated searches.
- **Instant search clear**: Added animated clear button (`HugeIcons.strokeRoundedCancel01`) with tactile feedback to immediately clear search query and reset results.

### Checklists & Bin / Trash
- **Checklist celebration**: Progress bar header displays celebratory micro-copy (`All complete! 🎉`) when 100% of checklist items are completed.
- **Auto-purge retention countdown**: Added 30-day retention countdown badges (`Archived Xd ago · Y days left`) to all trashed cards in the Bin for clear visibility before permanent deletion.

### Security & Media Fixes
- **IPv6 exposure mitigation**: Filtered out public IPv6 global unicast addresses (`2000::/3`) on manual sync device entry, keeping peer sync strictly bound to local private LAN / link-local subnets.
- **Camera permission handling**: Handled `CameraException` (`CameraAccessDenied`) in QR scanner with user guidance to enable camera permissions in system Settings.
- **Doodle thumbnail scaling**: Enhanced thumbnail renderer to calculate actual stroke bounding boxes and scale/translate drawings to fit thumbnail previews on tall mobile screens without clipping.
- **Vault storage statistics**: Updated vault stats provider to physically measure attachment and doodle files on disk (`filePath` and `thumbnailPath`), resolving `0 B` media reporting.

## [0.9.5] - 2026-11-01

### F-Droid Compliance & Privacy
- **Decoupled in-app update checks**: Removed automatic network calls to
  `api.github.com` on application startup and resume; removed "Check for Updates"
  action from Settings; removed update banner from Home screen. Nook is now
  100% offline-first at startup with zero outbound network traffic.
- **Dropped `REQUEST_INSTALL_PACKAGES`**: Removed package installation
  permission from `AndroidManifest.xml` to comply with F-Droid inclusion
  policies and security best practices.

### UI & UX Polish
- **Home empty state layout**: Added bottom clearance (`safeBottom + 72`) to the
  empty state container in `SliverFillRemaining`, preventing the extended "New Note"
  FAB from overlapping the "Your canvas is clear / Tap New Note below..." text on
  tall (e.g. 1080x2400) and compact displays.
- **Light mode status bar icons**: Explicitly configured `systemOverlayStyle` in
  `AppBarTheme` (`statusBarIconBrightness: Brightness.dark` in light mode), making
  status bar icons (battery, clock, wifi) clearly legible across Settings, Search,
  and Peer Sync screens.
- **Checklist card reactivity**: Fixed an issue where checklist cards on Home
  remained displaying "No tasks yet" after items were added in the editor.
  `NoteCard` and `NoteMinimalCard` now respond to metadata and note updates,
  `noteCardMetadataProvider` invalidates on checklist database writes, and
  `checklist_editor` touches note `updatedAt`.
- **Bin tab bar**: Enabled `isScrollable: true` with start alignment and custom
  horizontal padding on the Bin `TabBar`, preventing truncation of longer labels
  ("Notebooks", "Attachments") on narrow mobile screens.
- **Pin / Unpin icon semantics**: Inverted pin icon ternary across the editor
  app bar, overflow menu, and quick actions sheet. Unpinned notes now display
  standard pin (`strokeRoundedPin` for "Pin note"), while pinned notes display
  crossed-out pin (`strokeRoundedPinOff` for "Unpin note").
- **Onboarding tour**: Hidden "Skip" button on the final page (`Get Started`),
  and added rich animated screen mockups demonstrating text notes (`#journal`),
  task checklists (`[✓] Completed`), doodles (vector ink canvas), and
  noise-encrypted peer sync.
- **Version string formatting**: Sanitized update dialog version badges to avoid
  duplicate 'v' prefixes (`vv0.9.4`).

### Exports
- **Exports library** (new): Settings → Storage → Manage exports
  (`/settings/exports`). Stable folder `nook_exports` under app documents
  lists vaults, Markdown/HTML zips, HTML pages, and note PNGs with
  created/modified times + size. Open / share / delete from the list.
  Vault + bulk exports write here; note PNG share also copies into this
  folder (gallery share unchanged).

### Export
- **Bulk export** (issue #60): Settings → Storage → Export all notes —
  Markdown or HTML zip of every live note (`BulkExporter`). Soft-deleted
  notes excluded; empty vault errors instead of a silent empty archive.
  **Images** are copied into `notes/<note>/attachments/` with markdown/HTML
  refs; **doodles** export their rendered PNG thumbnail (stroke JSON is not
  portable). Single-note HTML share embeds image/doodle bytes as `data:` URIs
  so the file is standalone.
- **Share as HTML** (issue #61): note options → Share as HTML writes a
  standalone read-only page via the same renderer. Locked notes require
  vault unlock when enabled.

### Build
- **flutter_local_notifications** platform fixes for CI:
  - Android: core library desugaring enabled (`desugar_jdk_libs:2.1.4`) —
    required by the notifications plugin AAR metadata check.
  - Windows: `tool/patch_flutter_local_notifications_windows.dart` defines
    `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` in the plugin
    CMake (same MSVC issue class as `local_auth_windows`). Applied on
    Windows CI via flutter-prep when `patch-local-auth` is true.

### Navigation
- **Command palette** (issue #59): Ctrl/Cmd+K opens a fuzzy command palette
  (new note/checklist/doodle, from template, search, notebooks, tags, trash,
  settings, security, sync, logs). `/` still opens search. Desktop-first.

### Templates
- **Note templates** (issue #58): `templates` table (schema v7),
  `TemplateRepository` with idempotent built-ins (Meeting notes, Daily
  journal, Reading list, Blank checklist). Home FAB → “From template”;
  note options → “Save as template”. Creating a note from a template always
  inserts a new row — templates are never consumed.

### Security
- **Vault password (C1)** (issue #56): second secret gate for locked notes.
  Settings → Security → Vault password; PBKDF2 via shared KDF; session
  re-locks with the app. Not DEK wrapping — exported `.nook` vaults remain
  plaintext-on-disk (documented in the privacy explainer). C2 follow-up is #57.

### Editor
- **Markdown import** (issue #55): Settings → Storage → Import Markdown
  converts `.md` files into notes via AppFlowy’s `markdownToDocument`
  (headings, todos, lists, quotes, tables, images). Checklist tasks detect
  `NoteType.checklist`. Paste-as-markdown is handled by AppFlowy’s built-in
  paste codec. Direct `markdown` package dependency.
- **Note linking + backlinks** (issue #53): slash menu “Link to note” inserts
  `nook://note/<id>` hyperlinks; `note_links` cache rebuilt from AppFlowy JSON
  on every content save (editor, sync, import). Options → Linked notes shows
  outgoing + incoming links with missing-note badges. Drift `schemaVersion` → 5.
- Local **version history** for notes (issue #52): time-bucketed autosave
  snapshots (max 200/note), restore always snapshots current state first.
  Options sheet → Version history; route `/note/:id/history`. Revisions are
  local-only (not synced, not in `.nook` export). Drift `schemaVersion` → 4.

### Reminders
- Local note reminders (issue #54): `reminders` table (schema v6),
  `ReminderRepository` + injectable `ReminderScheduler`,
  `LocalReminderScheduler` via `flutter_local_notifications`. Android
  `POST_NOTIFICATIONS` / exact-alarm permissions declared. Options sheet →
  Reminders lists and deletes scheduled reminders; production scheduler
  ready for a date-picker UI in a follow-up.

### Editor
- **Note linking + backlinks** (issue #53): slash menu “Link to note” inserts
  `nook://note/<id>` hyperlinks; `note_links` cache rebuilt from AppFlowy JSON
  on every content save (editor, sync, import). Options → Linked notes shows
  outgoing + incoming links with missing-note badges. Drift `schemaVersion` → 5.
- Local **version history** for notes (issue #52): time-bucketed autosave
  snapshots (max 200/note), restore always snapshots current state first.
  Options sheet → Version history; route `/note/:id/history`. Revisions are
  local-only (not synced, not in `.nook` export). Drift `schemaVersion` → 4.

### Privacy
- In-app privacy explainer: Settings → Privacy → "How your data stays yours"
  covers where data lives, what P2P sync sends, what Nook never collects, and
  how to verify claims (issue #49). Copy is unit-tested against forbidden
  marketing phrases.

### Trash
- 30-day auto-purge of soft-deleted notes, notebooks, tags, and attachments
  on cold start (`TrashAutoPurger`). Bin screen shows a retention banner
  explaining the policy (issue #51).

### Security
- Extracted shared PBKDF2-HMAC-SHA256 helper to `lib/core/security/kdf.dart`
  (issue #47). `PinProvider` now delegates hashing/verification; stored PIN
  hash format is unchanged (`salt:iterations:derived`).

### Documentation
- Truth pass for public claims: README status is **v0.9.4** (was stale v0.8.2);
  theming described as curated seed-based Material 3 (wallpaper dynamic color
  was removed); trash Bin claims corrected (auto-purge later implemented in #51);
  export row describes `.nook` vault + PNG share.
- `AGENTS.md`: SDK constraint corrected to Dart `>=3.6.0`; seed-based theming
  documented; trash auto-purge marked planned-not-implemented; storage section
  records `schemaVersion` 3.
- `IMPLEMENTATION-CHECKLIST.md`: checked off implemented Phase 0/6 items with
  file references (CI workflow, encrypted DB bootstrap, attachment repository,
  vault export/import, in-app privacy screen, 64-bit ABI builds); search
  grouping and bulk export linked to issues #48 / #60.
- Masterplan §5.5/§5.8 annotate open items with issue links.
- F-Droid `full_description.txt`: theming/trash claims corrected to match code.
- Added GitHub issue templates (feature/bug/epic) and a PR template.

## [0.9.4] - 2026-09-24

### Sync
- Full note fidelity across devices: tags, checklist items, cover images,
  `createdAt`, and notebook metadata (id/name/color seed/icon) now transfer
  and are restored on merge, with missing notebooks/tags recreated under
  their original IDs so grouping survives.
- QR codes now encode the IPv4 multiaddr instead of a (usually
  unreachable) IPv6 link-local/ULA address.

### Sync UI
- The pairing code now appears on the receiver too — an incoming request
  auto-pushes the full-screen `SyncPairingScreen` on both sides so both
  devices verify the same code simultaneously.
- Pairing, transfer, and sync-screens scale sanely on tablets/desktops via
  max-width constraints and a side-by-side hub layout.

### Navigation
- The app no longer restores leaf sub-routes (`/home/search`, notebook/tag
  details, settings sub-pages) on cold start — a restored leaf had no
  parent page, leaving the back button dead and, for search, no way to
  navigate anywhere. Cold starts now land on a shell root instead.

## [0.9.3] - 2026-09-22

### Navigation
- Removed Tags tab from bottom navigation dock and wide NavigationRail.
  Tags remain accessible via the Collections screen's segmented button and
  deep-link routes.
- Collections screen FAB now creates notebooks or tags depending on the
  active tab, replacing the note-only MorphingEditorialFab.

### Android
- CI now builds a universal APK (all ABIs) alongside the split-per-abi APKs.

## [0.9.2] - 2026-09-21

### Crash & stability fixes (P0)
- **Missing `mounted` checks after async gaps.** Added guards in
  `note_editor_screen.dart` (5 `setState` calls), `checklist_editor.dart`
  (`_reorder`), `note_options_sheet.dart` (inline notebook/tag creation), and
  `qr_scan_screen.dart` (camera callback). Prevents framework crashes when the
  widget is disposed before the async callback fires.
- **Encryption key silently replaced on read failure.** `database.dart` now
  rethrows the exception from `flutter_secure_storage` instead of silently
  generating a new key — the old behavior could cause data loss by opening the
  vault with a different key than the one used to encrypt it.

### Conditional crash fixes (P1)
- **Null-unsafe `thumbnailBytes!` in sync orchestrator.** Extracted the
  nullable value into a local variable before the null check, preventing
  `thumbnailBytes` from being promoted unsafely after an async gap (2
  locations in `sync_orchestrator.dart`).
- **`return item!` without null check in `checklist_item_repository.dart`.**
  Replaced with an explicit `if (item == null) throw StateError` so a missing
  checklist item produces a clear error instead of a `Null check operator used
  on a null value` crash.
- **TCP async frame handler errors silently lost.** Wrapped
  `await _handleFrame(payload)` in a try-catch inside the `onData` callback in
  `tcp_sync_transport.dart` — in Dart, errors from an `async` listener callback
  go to the Zone's uncaught handler, not to the socket's `onError`, so frame
  processing failures were invisible.
- **Wi-Fi Direct EventChannel never re-subscribes.** Added `_listening = false`
  in the `onError` and `onDone` handlers of the EventChannel stream in
  `wifi_direct.dart`, so the next call to `_ensureListener()` creates a fresh
  subscription instead of permanently silencing Wi-Fi Direct events for the
  rest of the session.

### Data integrity fixes (P2)
- **FTS index desync on title/content changes.** `note_repository.dart`
  `updateNote` now writes to the FTS5 index when the title changes, and
  `updateContent` deletes the FTS row when `plainText` is null (content
  cleared), preventing stale search results.
- **Non-transactional notebook deletion.** `notebook_repository.dart`
  `softDeleteNotebookAndNotes` and `deleteNotebookAndNotes` are now wrapped in
  a `db.transaction()` so the notebook and its linked notes are atomically
  marked deleted — a crash between the two statements no longer leaves
  orphaned notes.
- **File deletion outside transaction in bin empty.** `note_repository.dart`
  `permanentlyDeleteAllDeleted` now deletes attachment files inside the same
  transaction that removes the database rows, so a crash mid-operation no
  longer leaves orphaned files on disk.

### Sync reliability (P2)
- **Busy-ack indistinguishable from empty-ack.** Added an `isBusy` field to
  `SyncAck` (`sync_bundle.dart`); the receiver now sends `isBusy: true` when a
  second bundle arrives during a pending transfer. The sender retries up to 3
  times with a 3-second delay instead of interpreting the empty ack as success.
- **TCP chunk reassembly has no timeout.** Added a 5-minute `Timer` on
  `sync_header` receipt in `tcp_sync_transport.dart` so the receiver times out
  cleanly if the sender crashes mid-transfer instead of hanging indefinitely.

### UX improvements (P2)
- **Search fires on every keystroke.** Added a 300ms debounce to the search
  input in `search_screen.dart` so rapid typing doesn't fire overlapping DB
  queries. The accessibility test was updated to pump past the debounce.

### Test improvements
- Accessibility smoke test updated to account for the 300ms search debounce.
- **955 tests passing, 0 analysis issues.**

## [0.9.1] - 2026-09-20

### Soft-delete Bin system — full round-trip with retrieval verification

Items are never hard-deleted from the UI anymore. Notes, notebooks, tags, and
attachments move to the Bin and can be restored with full data integrity.

#### Schema
- Added `deleted` (bool) and `deletedAt` (DateTime?) columns to **Notebooks**
  and **Tags** tables. Database migrated from schema v2 to v3.

#### Repository soft-delete / restore
- **NotebookRepository**: `softDelete`, `restore`, `getDeletedNotebooks`,
  `softDeleteNotebookAndNotes`, `permanentlyDelete`, `permanentlyDeleteAllDeleted`.
  Notes linked to notebooks; restoring a notebook preserves all note associations.
- **TagRepository**: `softDelete`, `restore`, `getDeletedTags`,
  `permanentlyDelete`, `permanentlyDeleteAllDeleted`. NoteTags associations
  preserved on restore.
- **AttachmentRepository**: `getDeletedAttachments`,
  `permanentlyDeleteAllDeleted`.

#### 4-tab Bin screen
- Complete rewrite of the trash screen -- renamed from **Archive** to **Bin**.
- `DefaultTabController` with four categorized tabs: **Notes**, **Notebooks**,
  **Tags**, **Attachments**.
- Per-tab empty states, per-item restore and destroy with confirmation dialogs.
- **"Empty Bin"** FAB destroys all categories at once with a total-count
  confirmation dialog.
- Shared `_BinTab` widget and `DeletedItem` model.

#### Notebook delete asks about notes
- Long-press delete on notebooks now shows a **two-choice dialog**:
  - **"Notebook only"** -- soft-deletes just the notebook; notes stay active
    (unlinked).
  - **"Notes too"** -- soft-deletes the notebook and all its notes into the Bin.
  - **"Cancel"** -- no-op.
- Replaced the old hidden checkbox which had a pre-existing bug:
  `StatefulBuilder` was resetting the checkbox state on every rebuild, so the
  "Also move all notes to trash" option never actually worked.
- Tags long-press delete also soft-deletes to Bin instead of hard-deleting.

#### Inline notebook / tag creation from note options
- Create notebooks and tags inline from the note options sheet without leaving
  the editor.

#### Add notes to notebook / tag from detail screens
- FAB + bottom sheet on both `NotebookDetailScreen` and `TagDetailScreen` to
  add existing notes to the notebook or tag.

#### Reactive card metadata + doodle preview
- `noteCardMetadataProvider` now watches `notesListProvider` for reactivity --
  card metadata updates live when notes are added or removed.
- Refactored `_fetchMetadata()` helper for shared thumbnail logic.
- `NoteDoodleCard` renders doodle thumbnails on the home screen.

#### Bug fixes
- Fixed pre-existing `StatefulBuilder` checkbox bug in notebook delete dialog.
- `noteCardMetadataProvider` no longer returns stale data after note mutations.

### Test improvements
- 15 new tests for notebook and tag screen dialog soft-delete behavior.
- 8 new round-trip retrieval verification tests in `bin_roundtrip_test.dart`
  proving data integrity survives delete then restore:
  - "Notebook only": notes stay linked, attachments preserved, tag associations
    preserved.
  - "Notes too": notebook link, image + doodle attachments, tag associations,
    checklist items all survive restore.
  - Multi-note stress test: 3 notes with mixed attachment types all restore
    correctly with notebook links intact.
- 4-tab Bin screen tests (11 tests covering all tabs, restore, destroy, and
  empty-all).
- 4 new notebook/tag repository tests for `permanentlyDelete` and
  `permanentlyDeleteAllDeleted`.
- **955 tests passing, 0 analysis issues.**

## [0.9.0] - 2026-09-13

### Performance overhaul — smoother scrolling, transitions, and animations

#### GPU performance (highest impact)
- **Removed 8 `BackdropFilter` instances** that forced expensive Gaussian blur
  rasterization every frame. Replaced with solid semi-transparent surfaces that
  achieve ~85% of the visual effect at near-zero GPU cost. Affected areas:
  mobile dock, search pill, editor app bar, settings section cards, checklist
  input pill, tags FAB/dialog/create sheet, notebooks create sheet.

#### Clip performance
- Replaced `Clip.antiAlias` with `Clip.hardEdge` on all note cards (banner,
  doodle, minimal). Removes sub-pixel anti-aliasing computation on every frame
  during scroll.

#### Repaint isolation
- Added `RepaintBoundary` around individual note cards in `SliverList.builder`
  (narrow stream + wide grid). A state change in one card no longer triggers
  repaint of all visible cards.

#### List diffing
- Added `ValueKey` to list items in sync history, sync send, sync devices,
  trash, tag detail, and locked notes screens. Enables efficient identity-based
  reconciliation during insertions, removals, and reordering.

#### Image optimization
- Added `cacheWidth`/`cacheHeight` to `Image.file` in scroll-path images to
  constrain decoded bitmap memory.
- Added `gaplessPlayback: true` to 4 `Image.file` widgets to prevent flicker
  during rebuilds.

#### Page transitions
- Reduced transition duration from 500ms/350ms to 350ms/250ms for snappier feel.
- Switched curve from `fastLinearToSlowEaseIn` to `easeOutCubic`.
- Reduced slide distance from 5% to 3% for subtlety.
- Replaced all 11 `MaterialPageRoute` calls with `EditorialPageRoute` (custom
  `PageRouteBuilder`) for consistent visual language across the app.

#### Editor performance
- Replaced 3 empty `setState(() {})` calls with `ValueNotifier<int>` for
  undo/redo version tracking. Only the app bar rebuilds on undo/redo, not the
  entire editor screen.

#### State preservation
- Added `AutomaticKeepAliveClientMixin` to `HomeScreen`, `NotebooksScreen`,
  and `TagsScreen` to preserve scroll position and loaded data across tab
  switches.

#### DB query batching
- New `noteCardMetadataProvider` pre-fetches tags, notebook names, checklist
  items, and thumbnails in 4 parallel batch queries instead of 2N+2 per-card
  queries. For a list of 20 notes, this reduces DB round-trips from 42 to 4.
- Added `getTagsForNotes()`, `getItemsForNotes()`, `getNotebooksByIds()` batch
  methods to repositories.
- All 4 card types accept `preloadedMetadata` — zero individual DB queries when
  data is pre-loaded.

### F-Droid reproducible builds
- Replaced `mobile_scanner` (Google ML Kit) with `camera` + `zxing2` (pure Dart)
- Added `tool/patch_fdroid_sqlite.dart` to compile SQLCipher from source
- Updated CI to build SQLCipher amalgamation from source for reproducible builds
- Set `PUB_CACHE` in CI to match F-Droid build server path
- Added stub OpenSSL headers for NDK cross-compilation
- Switched F-Droid metadata to reproducible build pattern (Binaries, AllowedAPKSigningKeys)
- Fixed deprecated `G_APPLICATION_FLAGS_NONE` on Linux
- Extract Flutter version from CI file instead of hardcoding

## [0.8.6] - 2026-08-30

### Deep sync audit — 34 bugs fixed
A comprehensive security and reliability audit of the sync stack (transport,
protocol, merge resolver, orchestrator, UI) identified and fixed 34 issues
across two rounds.

#### Transport & protocol (Critical/High)
- **TOCTOU race in `getOrCreateSeed()`.** Two concurrent callers could each
  generate a different seed; the first caller's identity was silently lost.
  Fixed with a `Completer` mutex — the second caller now awaits the first's
  in-flight future instead of racing.
- **Stream leak in `connectToDevice()`.** If `sendData` threw, the libp2p
  stream was never closed. Wrapped the entire send block in `try/finally`
  with `stream.close()`.
- **`maxFrameLength` raised from 512 MB → 100 MB.** A 512 MB cap on an
  in-memory buffer is a denial-of-service vector on resource-constrained
  mobile devices.
- **`reassembleChunks` validates total length.** Mismatched chunks now throw
  `ArgumentError` with chunk count and expected vs actual byte counts.
- **`verifyChecksum` uses constant-time comparison.** XOR each code unit and
  OR into an accumulator to prevent timing side-channel attacks when
  comparing checksums.
- **`SyncNoteEntry.fromCbor` validates required fields.** Missing or
  wrong-type `noteId`/`syncVersion`/`updatedAt`/`deviceOriginId` now throw
  `FormatException` instead of raw `TypeError` killing the entire bundle.
- **`SyncCipher.decrypt` enforces minimum frame length (28 bytes).** Frames
  shorter than 12-byte nonce + 16-byte MAC now throw `ArgumentError`.

#### Merge resolver
- **`_overwrite` passes note `type` to `updateNote`.** Previously omitted,
  causing overwrites to reset note type to the column default.
- **`_overwrite` guards null content keys.** CBOR omits null-valued map
  entries; a sender that did not set `deltaContent`/`plainText` no longer
  clobbers the receiver's content. Explicit null values still clear it.
- **Collision path preserves `pinned`/`locked`.** When `insertAsNew` detects
  an ID collision and generates a new note, `pinned` and `locked` from the
  incoming note are now applied in a follow-up update.

#### Orchestrator
- **Conflict resolution removes the card from state immediately.** Prevents
  double-taps from triggering duplicate DB operations (e.g. "keep both"
  calling `insertAsNew` twice).
- **Busy ack on dropped bundles.** Incoming bundles that arrive while the
  orchestrator is already processing are now acknowledged with a busy signal
  instead of being silently dropped.
- **Discovery loop self-recovery.** If the periodic mDNS discovery loop fails,
  it now retries after a backoff instead of staying dead.
- **Discovery exception logging.** Exceptions during mDNS discovery are now
  logged instead of swallowed.

#### Crypto
- **`IdentityStore.getOrCreateSeed` uses `Random.secure()`** for mDNS
  instance names instead of predictable `Random()`.
- **`IdentityStore.clear()` resets the pending Completer.** A `clear()` call
  during an in-flight `getOrCreateSeed()` no longer leaves a dangling
  `Completer` that hangs subsequent callers.

#### Mock transport
- **`MockSyncTransport.dispose` closes all controllers safely.** Double-
  dispose is now safe (checks `isClosed` before closing the pairing
  controller).

#### UI fixes (second audit round)
- **QR dialog: stop advertising on confirm.** `_confirmed()` now calls
  `stop()` before popping the dialog, fixing a resource leak.
- **QR dialog: dismiss on system back.** `PopScope.onPopInvokedWithResult`
  now stops advertising AND dismisses the dialog instead of leaving it
  stranded.
- **Conflict card: double-tap guard.** State is removed before the async
  resolution begins, preventing duplicate operations.
- **Settings sync devices: FutureBuilder flicker.** Converted from
  `ConsumerWidget` to `ConsumerStatefulWidget`; the future is created in
  `initState` instead of `build`.
- **Receive screen: clear stale addresses.** `_ownAddresses` is now cleared
  when stopping advertising.
- **IncomingPairingCard: double-tap protection.** Accept/reject buttons are
  disabled while the first tap is in-flight (`_busy` flag).
- **Send screen: mounted check.** Added `mounted` check after the confirm
  dialog before reading orchestrator state.

### Test improvements
- **21 new sync gap tests** covering:
  - `SyncNoteEntry.fromCbor` validation (missing noteId, wrong syncVersion,
    missing deviceOriginId, minimal valid)
  - `reassembleChunks` integrity (mismatch throws, match succeeds)
  - Overwrite with null content keys (no clobber, explicit null clears)
  - `insertAsNew` collision preserving pinned/locked
  - Concurrent `getOrCreateSeed` (Completer mutex correctness)
  - `clear()` resetting the pending Completer
  - `MockSyncTransport` dispose (closes controllers, double-dispose safe)
  - Conflict deduplication (reapplied bundle resolves, then goes stale)
  - `verifyChecksum` constant-time comparison edge cases
  - Error overwrite guard (ignore preserves note)
- **Shape recognizer skip fixed.** Replaced placeholder with 3 real
  regression fixtures (rotated rectangle, noisy circle, diagonal line).
- **Total: 896 tests pass** (was 875), 0 skipped, 0 failures.

## [0.8.5] - 2026-08-30

### Shape recognizer fix
- **Mid-confidence suggestion UI now wired.** The controller had
  `acceptPendingSuggestion()` / `dismissPendingSuggestion()` methods but no
  widget ever called them — shapes drawn with moderate wobble (confidence
  0.38–0.60) were silently dropped. A suggestion chip now appears offering
  "Make it a rectangle?" with Yes/No, auto-dismissing after 4 seconds.
- **Auto-snap threshold lowered from 0.75 → 0.60.** Most hand-drawn shapes
  landed below the old threshold due to natural wobble, making the recognizer
  feel broken. Shapes with ≥60% confidence now snap immediately.
- **Suggestion threshold lowered from 0.45 → 0.38.** More shapes enter the
  suggestion path instead of being silently ignored.

### Compose FAB continuity
- **MorphingEditorialFab added to Notebooks and Tags pages.** The compose
  FAB (Quick Thought / Checklist / Doodle) now appears on all main
  navigation tabs, not just Home. Inner-screen FABs are hidden when
  embedded inside `CollectionsScreen`.

### Test improvements
- Shape recognizer test suite expanded from 20 → 58 tests covering every
  shape type, edge cases, negative cases, boundary conditions, and
  `ShapeMatch` properties.
- Controller tests expanded with shape-snap integration tests (auto-snap,
  revert, suggestion accept/dismiss, toggle, eraser guard).
- Checklist strikethrough animation test fixed (was flaky due to async DB
  toggle).
- Onboarding tests updated for the 4-page flow (Welcome → Note Types →
  Vibe → Ready).

## [0.8.4] - 2026-08-16

### Sync reliability
- **Doodles are no longer lost in sync.** Inline editor doodles were created
  with only a document node and never an attachment row, so they were skipped
  when packing a sync bundle and the receiver got an empty doodle. Saving a
  doodle now also creates its attachment row.
- **Pairing now requires both devices to accept the same code.** The PIN stays
  visible on the sender in a "waiting for the receiver…" state while it dials,
  and the transfer only starts once both sides confirm. A failed connection
  keeps the PIN on screen with a retry instead of silently proceeding.
- **mDNS discovery now actually finds devices.** The periodic query re-fired
  every 5s while each lookup held the mDNS port for its full 10s timeout, so
  overlapping queries failed to bind (especially on Android). Queries now run
  back-to-back, one at a time.
- **QR codes are high-contrast black-on-white** with square modules — crisp
  edges that scan reliably on small phone screens.
- The receive screen gains a prominent **"Scan a sender's QR code"** action,
  and the send/receive screens stop stretching absurdly on large displays.

## [0.8.3] - 2026-08-16

### Quick Share-style cross-device sync

- **QR code pairing**. The receiver's "Receive Notes" screen now shows its
  connection address as a scannable QR code; the sender's camera scans it and
  dials straight in — no mDNS needed. Manual address entry is still there for
  firewalled or client-isolated networks.
- **Send to phone from desktop**. On Windows/Linux the Send screen gains a
  **"Send via QR"** action: it shows this device's QR code, the phone scans it
  with its camera, and the desktop pushes the selected notes back after
  pairing. The phone's Receive screen also has a **Scan QR** option to dial a
  desktop directly.
- The QR-scanning device is no longer forced to be the sender: whoever approves
  pairing can transfer, so pairing direction and data direction are now
  independent.
- **Wi-Fi Direct discovery (Android)**. Receivers create a Wi-Fi Direct group
  and advertise over DNS-SD, so devices on different Wi-Fi networks can still
  find and connect (the Quick Share mechanism). Senders join the group and dial
  over the P2P link; a manual "Add device by address" fallback remains when
  multicast or P2P is blocked.

### Discovery reliability
- mDNS now pins the active network interface, binds the multicast socket to it,
  and disables `SO_REUSEPORT` on Android — fixing discovery on devices where
  the default interface binding picked the wrong NIC.
- Fixed a shutdown race that crashed discovery with
  `Bad state: Cannot add event after closing` when stopping/restarting.

### Other
- Notebook and Tag creation sheets were refactored into stateful widgets that
  own their controllers.
- Android now declares the camera permission and iOS/macOS the camera usage
  string for QR scanning.

## [0.8.2.3] - 2026-08-15

### F-Droid compatibility
- Disabled the `Dependency metadata` APK signing block AGP adds by default
  (`dependenciesInfo { includeInApk = false; includeInBundle = false }`). The
  block is encrypted with a Google Play key, so F-Droid's APK scanner rejects
  any APK that carries it.
- Version bumped to `0.8.2+4` so the fixed APK is built and published.

## [0.8.2.2] - 2026-08-15

### Reproducible F-Droid builds
- Committed `pubspec.lock` (previously gitignored) so F-Droid resolves the
  exact dependency set from the manifest instead of the latest compatible
  versions.

## [0.8.2.1] - 2026-08-15

### CI
- The signing step now reads its secrets from job-level `env` so the real
  keystore password is never interpolated into the workflow file.

## [0.8.2] - 2026-08-15

### Store-ready builds
- Restored the monotonic version scheme (`version: 0.8.2+3`), so every release
  carries a strictly increasing `versionCode` for F-Droid and IzzyOnDroid.
- Release APKs are now signed with a real release keystore (stored as CI
  secrets, never committed), and CI publishes a **universal** signed APK in
  addition to the split-per-ABI ones — ready for store distribution.
- Added `fastlane/metadata` (title, short/full descriptions, per-version
  changelogs) used by both IzzyOnDroid and F-Droid to list the app.

## [0.8.1] - 2026-08-15

### In-app update notifications
- Nook now checks the GitHub releases feed and lets you know when a new version
  is published — no more guessing whether the build you have is current.
- A glass **"Update available"** banner appears on Home when a newer release
  exists, with one-tap **Update** (opens the release page) and **Later** to
  dismiss it.
- **Settings → About → "Check for Updates"** runs a manual check and shows the
  release notes; the tile reports *Checking…* / *vX.Y.Z* / *Up to date*.
- Checks are throttled (once per 6 hours) and re-run on app resume; your
  dismissal is remembered per version and clears when a newer release appears.
- Tagged with the new `updates` domain in the in-app log viewer.

## [0.8.0] - 2026-08-15

### Lossless media sync, export & import
- Notes now travel with **no data loss**: images and doodle strokes (sidecar +
  thumbnail bytes) are bundled, restored byte-for-byte, and re-pointed onto the
  target device.
- Media paths baked into a note's document are rewritten **structurally**
  (`lib/sync/media_path_rewriter.dart`), so a Windows-sourced vault
  (`C:\Users\...` paths, JSON-escaped backslashes) imports and syncs correctly
  onto Android and other devices.
- Doodles are restored in the canonical `DoodleStorage` layout after sync, so
  strokes stay editable on the receiving device; thumbnails are shipped as
  bytes because they cannot be regenerated offline.
- Imported/synced notes keep their notebooks via `notebooks.json`; a missing
  notebook reference falls back to a placeholder instead of a foreign-key error.

### mDNS discovery reliability
- Android `MulticastLock` acquired for the sync session (pure-Dart wrapper +
  Kotlin channel) so discovery survives Wi-Fi/LAN.
- Unsolicited mDNS announcements (every 4s) in addition to PTR responses, so a
  discoverer whose query lands in a gap still finds the device.
- Patched `mdns_dart` 2.2.1's socket leak (closed on query done **and**
  cancellation); applied by CI's `flutter-prep` action.
- Real failure reasons are now logged instead of a stuck "Searching for
  devices..." state.

### Step-by-step logging
- Every step of sync and export/import is logged through the in-app log viewer
  (`Settings → Developer → App Logs`), tagged `sync` / `database` — from device
  found, pairing, dial, transfer and ack, to per-note attachment restore and
  delta re-pointing.

### End-to-end sync tests
- New `test/sync/libp2p_sync_e2e_test.dart`: two real libp2p hosts on loopback
  (no multicast) run the full flow — device finding, pairing confirm/reject,
  media note sync with byte-identical bytes + canonical doodle layout, and
  re-sync overwrite without duplicates.
- New transport knobs (`discoveryNetworkEnabled`, `debugInjectDiscoveredPeer`)
  keep discovery hermetic in tests while exercising real dials.

### Trash & storage polish
- Trash now shows archived attachment thumbnails with a "+N" badge.
- Import summary reports notebooks created; export report warns about
  attachments missing on disk.

## [0.7.9.2] - 2026-08-14

### Alpha status + release pipeline
- Declared **alpha** status in the README; sync is explicitly marked as still
  in testing/development (loopback tests green, physical-device validation
  pending).
- CI (`CI & Release`) is now industry-grade: `workflow_dispatch` trigger,
  concurrency cancel-in-progress, per-job timeouts, and a shared composite
  `flutter-prep` action (pub get + patches + codegen) used by every job.
- **New artifacts shipped per release:** macOS (`nook-macos-*.zip`, unsigned
  `.app`) and Linux (`nook-linux-*.tar.gz`) join Android APKs, the Windows zip
  + Inno Setup `.exe`, and the iOS zip in the GitHub release.
- `tool/build_installer.dart` now fails loudly (non-zero exit) when a real
  build cannot produce the `.exe` because `iscc` is missing; `--dry-run` still
  validates the `.iss` on any host. CI verifies the installer was produced
  before uploading.
- Fixed the placeholder installer home URL (`prit-007/nook`).

## [0.7.9] - 2026-08-14

### Version single source of truth
- Added `package_info_plus`; app version now loads at runtime from the built
  binary (generated from `version:` in `pubspec.yaml`), so there is exactly
  one place to bump it. `AppInfo` became a `FutureProvider`; the Settings
  "Version" tile and About "EDITION" line read from it automatically.
- Updated `settings_screen_test.dart` to mock `PackageInfo`.

### Bug fixes
- Fixed a 4px `RenderFlex` overflow in the editor's auto-hiding glass app bar
  on narrow (landscape-phone) widths. Date and notebook/tag metadata are now
  merged into a single ellipsized subtitle line (`Aug 14, 2026 · Notebook |
  #tag`), so metadata renders on narrow screens too without overflowing.

### Logs screen polish
- Rewrote the diagnostic logs tour overlay: walkthrough cards are constrained
  to `420px` so they never stretch into unreadable rectangles on desktop.
- Moved the Help affordance from a bottom-floating FAB to a frosted pill pinned
  to the top-right safe area.
- Elevated the tour typography (tight tracking, heavy weights) and switched to
  HugeIcons throughout; frosted surface mask replaces the black overlay.

## [0.7.8] - 2026-08-14

### Icon system — Hugeicons stroke-rounded migration
- Replaced **all** Material Icons (`Icons.xxx`) and Lucide Icons
  (`LucideIcons.xxx`) with `HugeIcons` stroke-rounded variants
  (`hugeicons ^1.1.7`) across the entire codebase (50+ lib files, 20+ test
  files).
- Removed `lucide_flutter` and unused `cupertino_icons` dependencies.
- Design language: stroke-rounded for inactive states, solid/duotone for
  active states; rounded shape language for editorial luxury aesthetic.
- `empty_state.dart` icon field widened from `IconData` to
  `List<List<dynamic>>` to accept HugeIcon data; all call sites updated.
- Test files migrated from `find.byIcon(...)` to
  `find.byWidgetPredicate((w) => w is HugeIcon && w.icon == HugeIcons.xxx)`.
- All `prefer_const_constructors` lint issues resolved; `flutter analyze`
  reports zero issues.

### About screen — editorial "About Us" page
- `SettingsAboutScreen` rewritten as a full editorial "About Us" page with
  luxury editorial copy: vision statement, zero-telemetry philosophy, flow
  design principles, and developer's paradise credits.
- Glassmorphic section cards, Playfair Display serif headers, Inter body
  text, and frosted pill badges for license/technology tags.
- Fixed `AppInfo.version` mismatch: the in-app constant was stale at `0.7.1`
  while `pubspec.yaml` read `0.7.7+1`. Both are now `0.7.8+1`.

### App icon & branding — all platforms
- Launcher icons generated with `flutter_launcher_icons ^0.14.4`
  (config at the bottom of `pubspec.yaml`). Sources live in `assets/icons/`:
  `favicon_fg.png` (transparent foreground) + `favicon_full.png` (full logo).
- Android adaptive icon: transparent foreground over a `#FBFBFB` background
  (color resource in `android/app/src/main/res/values/colors.xml`), safe-zone
  inset for launcher shape masking, plus regenerated legacy `mipmap-*` icons.
- iOS, macOS (`AppIcon.appiconset`), and Windows (`app_icon.ico`, 256px)
  app icons regenerated from the same art.
- **Linux window icon**: `linux/runner/icon.png` is bundled into
  `bundle/data/` by the install rule in `linux/CMakeLists.txt` and applied in
  `linux/runner/my_application.cc` via `gtk_window_set_icon_from_file`
  (resolved off `fl_dart_project_get_assets_path`). The runner previously set
  no window icon.

### Windows installer — Inno Setup
- New `tool/build_installer.dart` (pure `dart:io`, no new deps): reads the
  version from `pubspec.yaml`, writes `build/installers/nook_setup_<ver>.iss`,
  and compiles it with the Inno Setup compiler (`iscc`; `--dry-run` validates
  ISS generation on any host, `--iscc <path>` points at the compiler).
- Installer features: stable `AppId` (clean upgrades), `PrivilegesRequired=lowest`
  + `DefaultDirName={localappdata}\nook` (**no admin**), `WizardStyle=modern`,
  LZMA2 solid compression, 64-bit install, GPL license page, Start Menu folder
  + **opt-in** desktop shortcut, launch-after-install.
- CI (`build-windows` job) installs Inno Setup via Chocolatey, runs the
  installer build, and ships `nook_setup_*.exe` in the Windows artifact;
  tag releases now attach the `.exe` alongside the zip and APKs.
- Note: `flutter build windows` + `iscc` only run on a Windows host; the script
  fails fast with a clear message otherwise.

## [0.7.7] - 2026-08-13

### Developer tooling — in-app log viewer
- `talker_flutter` powers an in-app log viewer at `Settings → Developer → App
  Logs` (`lib/features/settings/settings_logs_screen.dart`): a `TalkerScreen`
  themed to the app (custom colors for errors, warnings, info, debug, verbose,
  plus distinct `sync`, `database`, `editor`, `security` domain keys), newest
  first and expanded by default, with a pure-Flutter first-visit help tour.
- Global `talker` instance in `lib/core/providers/talker_provider.dart`;
  `FlutterError.onError` and `PlatformDispatcher.instance.onError` feed into it
  from `main.dart`, so uncaught framework/async errors are visible in-app.
- Logging calls added across repositories, sync, editor, security, and settings
  (`nookLog` with domain keys).
- `tool/patch_talker_flutter.dart` wraps the package's `ListTile`s in a
  `Material` to silence the "ink splashes may be invisible" framework warning.

### Desktop & tablet layout polish
- The wide-shell `NavigationRail` is pinned to a fixed 80px rail
  (`lib/core/widgets/app_shell.dart`); dual-pane Home/Notebooks/Tags tint their
  left list pane with `scheme.surfaceContainerLow`.

### Global keyboard shortcuts
- `lib/core/widgets/keyboard_shortcuts.dart` binds `/` and Ctrl/Cmd+K → search,
  Ctrl/Cmd+N → new note on desktop/web. A focus guard suppresses them while a
  text input is focused (`EditableText` ancestry or the editor's nested
  `FocusScope`), so `/` still opens AppFlowy's slash menu while editing.
  Covered by `test/core/widgets/keyboard_shortcuts_test.dart`.

### Mobile editor — slash menu + toolbar
- `tool/patch_appflowy_editor.dart` now also patches `slash_command.dart`: on
  mobile, `/` inserts the slash character and consumes the event instead of
  doing nothing (the SelectionMenu overlay is unusable on touch — it closes the
  soft keyboard and needs hardware-keyboard navigation).
- The editor is wrapped in `MobileToolbarV2` (translucent, note-themed) with a
  custom blocks menu (H1/H2/H3, bulleted/numbered lists, checkbox, quote), a
  Doodle action that opens the doodle canvas, and text-decoration. The old
  `_FloatingFormatBar` pill was removed.
- New ADR: `docs/adr/0008-mobile-editor-toolbar-and-global-shortcuts.md`.

### Fixes
- Logs screen now shows a back button (help moved to a floating frosted chip).
- `ListTile` ink-splash warnings fixed in the trash screen and the security
  screen's frosted glass cards.

## [0.7.5] - 2026-08-13

The sync transport is rebuilt on **libp2p over UDX** — a server-less, account-free
peer-to-peer link with Noise encryption and Yamux multiplexing. The legacy TCP
transport stays behind a fallback flag.

### Sync — libp2p UDX transport (default)
- Default transport is now `dart_libp2p` over UDX (UDP-based reliable transport):
  Noise encryption + Yamux stream multiplexing, loopback-testable in CI.
  (`lib/sync/transport/libp2p_sync_transport.dart`)
- **Stable device identity.** A 32-byte Ed25519 seed is sealed in the platform
  keystore on first run and derived into a permanent libp2p peer id afterwards —
  no more random UUID per launch. (`lib/sync/crypto/identity_store.dart`)
- New wire envelope: `[4-byte big-endian length][32-byte SHA-256][CBOR]` with the
  checksum verified *before* deserialization, and one `SyncMessage`
  (`pairingRequest/pairingAccepted/pairingRejected/dataBundle/ack`) per stream
  using half-close request/response. (`lib/sync/protocol/sync_message.dart`)
- Nook's own mDNS fork (`_syncnotenet._udp`) advertises a `devicename=` TXT
  record so peer names need no extra round-trip, and splits advertise/discover
  modes to match the one-directional sync flow.
  (`lib/sync/discovery/nook_mdns_discovery.dart`)
- **Distinct failure outcomes.** Rejections, timeouts, connection losses,
  cancellations, and protocol errors are categorized and drive separate UI
  treatments — a declined transfer shows an amber "Transfer Declined" instead of
  a generic red error; timeouts and dropped links offer a retry.
- The legacy `TcpSyncTransport` remains available via `useTcpFallback: true`.

### Testing & tooling
- Loopback UDX integration tests run between two in-process libp2p hosts with no
  multicast (`test/sync/libp2p_transport_test.dart`,
  `test/sync/libp2p_integration_test.dart`). The real-mDNS round trip is tagged
  `network` and skipped in CI.
- CI now runs `flutter test --coverage -x network`.
- Added Android (INTERNET, network state, Wi-Fi multicast, NEARBY_WIFI_DEVICES),
  iOS (NSLocalNetworkUsageDescription + NSBonjourServices), and macOS
  (network.client/server) permissions for discovery + transfer.
- Version bumped to 0.7.5+1.

## [0.7.2] - 2026-08-13

Tablet layouts, accessibility pass, and a resilient release pipeline.

### Tablet & foldable
- Adaptive single-pane to dual-pane master–detail layouts for home, notebooks,
  and tags. On larger screens (tablets, foldables) selecting a note, notebook,
  or tag fills a preview pane instead of pushing a new screen — instant
  preview with no navigation depth.
- New preview panes: note preview, notebook detail, and tag detail. Compact
  (phone) layouts still navigate the classic way.

### Accessibility
- Semantic labels, button roles, and hints added across home, notebooks, tags,
  search, sync, and the editor — every interactive element is announced by
  TalkBack/VoiceOver.
- WCAG AA contrast: the color picker and swatches pick white or near-black
  foreground from relative luminance instead of hardcoded white.
- Touch targets audited against the Material 48x48dp minimum.
- The reduce-motion preference is honored by masked reveals, the editorial
  FAB, and card entrance animations.

### Tooling
- The release step is now resilient: Android APKs always ship on a tag even if
  the Windows or iOS build is flaky — only artifacts from successful builds
  are published. APKs stay as direct per-ABI downloads, no zip wrapper.
- Version bumped to 0.7.2+1.

## [0.7.1] - 2026-08-12

Encrypted sync, editorial motion, and multi-platform release builds.

### Sync & security
- End-to-end encryption for device-to-device sync: ECDH key exchange plus
  AES-GCM session cipher (`cryptography`/`pointycastle`), integrated into the
  TCP sync transport.
- PIN pairing screens rebuilt on `pin_code_fields` — the six-digit code now
  renders in a tactile, tap-to-copy field on both the sender and receiver.
- **Vault encryption at rest is now real.** The `sqlite3` build hook bundles
  the SQLCipher library, so `PRAGMA key` actually encrypts the on-disk
  database. Previously the plain `sqlite3` build silently ignored the pragma
  and wrote plaintext; the no-op `sqlcipher_flutter_libs`/`sqlite3_flutter_libs`
  shims are removed. New installs start encrypted; existing pre-0.7.1 vault
  files are not readable and should be re-imported.

### Editor & UI
- GSAP-style masked-reveal macro-typography: titles on tags, trash, and
  notebook detail slide up from an invisible baseline mask.
- Staggered masked entrances for tag pills, trash rows, and note grids.
- Parallax card motion on home, tag, and notebook card grids — cards drift
  from their grid slot as you scroll, giving the layout physical weight.
  All animation respects the reduce-motion preference.

### Tooling
- CI publishes release artifacts per Android ABI (`--split-per-abi`), plus a
  zipped Windows build and an unsigned iOS build, assembled into a single
  GitHub release whose body is generated from this changelog.
- Version bumped to 0.7.1+1.

## [0.7.0] - 2026-08-12

Major reliability and correctness release: a deep bug sweep across the sync
protocol, data layer, editor, and UI.

### Sync
- Received bundles are now processed serially, so back-to-back frames can no
  longer interleave database writes or acknowledgments.
- Attachment restore is idempotent: stale rows are removed before overwrite,
  doodle layers upsert instead of colliding on primary keys, and image IDs are
  preserved — re-syncing a note no longer duplicates files or rows.
- Frame writes are atomic per socket; a maximum frame size guards against
  memory-exhaustion; protocol version is validated on receive.
- Soft-deleted notes are never resurrected by sync; `syncVersion` bumps no
  longer drift `updatedAt`; clock-skew no longer causes incorrect overwrites.
- Transport cleanup now cancels all subscriptions and closes the pairing
  controller; a second device is rejected mid-transfer.

### Data layer
- Production vault now opens the encrypted on-disk database instead of
  in-memory, so data survives app restarts.
- Foreign keys are enforced; note deletion cascades to tags, checklists,
  attachments, and full-text search; multi-statement operations are
  transactional.
- `updateNote` no longer silently clears `notebookId`; `updateContent` keeps
  sync timestamps intact; `toggleChecked` is atomic; FTS5 queries are
  sanitized.
- Doodle saves write the sidecar file before creating the attachment row.

### Editor & UI
- Doodle strokes are persisted before the canvas closes, preventing data loss.
- Safe hex color parsing everywhere (no more crashes on malformed seeds).
- Editor saves no longer race disposal and keep the in-editor note fresh.
- Vault import/export, privacy screen, and live vault stats shipped.

## [0.6.2] - 2026-08-12

UI/UX redesign of the sync and settings surfaces — Lucide iconography, polished
copy, and a fixed conflict card crash.

### Sync screen
- Layout replaced with "glass mode" cards; Send and Receive actions promoted as
  prominent tappable cards.
- "Send to Device" card and a Sync History action moved into the app bar.

### Send flow
- Send screen now has a search bar for filtering the note selection list.
- Empty state copy updated to "No notes found."

### Receive flow
- Discoverable toggle with updated "Make this device visible" copy.
- Switched to a `LucideIcons.smartphone` device-name icon.

### Pairing & Transfer
- Pairing screen rewired: "Confirm Identity" trusted copy, Confirm / Cancel
  actions.
- Transfer screen reworked into distinct states — "Establishing Link...",
  "Beaming Notes..." / "Receiving Notes...", "Transfer Complete",
  and "Transfer Failed" — with the idle-state Cancel button removed.

### Conflict resolution (`ConflictCard`)
- Redesigned as an editorial split view with a tinted local panel
  ("This device") and an incoming remote panel ("Incoming"), using
  "Keep this device / Keep incoming / Keep both" actions.
- Fixed a crash where `CrossAxisAlignment.stretch` inside a min-height column
  threw an infinite-height assertion when the card rendered in a scrollable.

### Settings
- Appearance, Security, Storage, and About screens refreshed with Lucide icons
  and consistent layout.

### Other
- Swapped Material Icons for `LucideIcons` across sync UI.
- Widget tests updated for the new labels and icon assertions.

## [0.6.1] - 2026-08-12

### Fixed
- Sync conflict resolution: "Keep both" / "Keep remote" correctly preserve the
  note id and resolve the conflict; pairing screen full wiring.
- Applied `dart format` repo-wide.

## [0.6.0] - 2026-08-11

Editor UX upgrades, shape assist, checklist polish, and the CI release pipeline.

- Note editor: 300px reachability buffer, zen mode, glass app bar with dynamic
  date format, floating formatting pill.
- Checklist editor: animated progress bar, swipe-to-check, floating glass input
  pill, reorderable list with keyboard-aware padding.
- Doodle: `shapeAssistEnabled` toggle, rectangle snap detection, v2 codec with
  `isPerfectShape` field, backward-compatible deserialization.
- Doodle toolbar: shape assist as a toggle (not a tool), `activeColor` param.
- Sync: bonsoir TCP transport (replaces `nearby_service`), `_ackCompleter`
  cleanup, receive/send screen wiring, history refresh after clear.
- CI: GitHub Actions release pipeline with `softprops/action-gh-release`,
  tag-triggered APK builds, and auto-generated release notes.

[Unreleased]: https://github.com/prit-007/nook/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/prit-007/nook/compare/v1.1.3...v1.2.0
[1.1.3]: https://github.com/prit-007/nook/compare/v1.1.2...v1.1.3
[1.1.2]: https://github.com/prit-007/nook/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/prit-007/nook/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/prit-007/nook/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/prit-007/nook/compare/v0.9.7...v1.0.0
[0.9.7]: https://github.com/prit-007/nook/compare/v0.9.6...v0.9.7
[0.9.6]: https://github.com/prit-007/nook/compare/v0.9.5...v0.9.6
[0.9.5]: https://github.com/prit-007/nook/compare/v0.9.4...v0.9.5
[0.9.4]: https://github.com/prit-007/nook/compare/v0.9.3...v0.9.4
[0.9.3]: https://github.com/prit-007/nook/compare/v0.9.2...v0.9.3
[0.9.2]: https://github.com/prit-007/nook/compare/v0.9.1...v0.9.2
[0.9.1]: https://github.com/prit-007/nook/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/prit-007/nook/compare/v0.8.6...v0.9.0
[0.7.8]: https://github.com/prit-007/nook/compare/v0.7.7...v0.7.8
[0.7.7]: https://github.com/prit-007/nook/compare/v0.7.5...v0.7.7
[0.7.5]: https://github.com/prit-007/nook/compare/v0.7.2...v0.7.5
[0.7.2]: https://github.com/prit-007/nook/compare/v0.7.1...v0.7.2
[0.7.1]: https://github.com/prit-007/nook/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/prit-007/nook/releases/tag/v0.7.0
[0.6.2]: https://github.com/prit-007/nook/compare/v0.6.1...v0.6.2
[0.6.1]: https://github.com/prit-007/nook/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/prit-007/nook/releases/tag/v0.6.0