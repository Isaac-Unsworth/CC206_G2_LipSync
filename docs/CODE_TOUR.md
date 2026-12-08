# Code Tour & Customization Map

Use this guide so every team member can explain each file's responsibility and customize visuals or Approach A tuning from a single source of truth.

## 1. Entry Point (`lib/main.dart`)
- `main.dart`: Initializes Flutter bindings, loads saved `AppSettings` (`defaultFps`, `themeMode`, `reduceMotion`) via `SettingsService`, applies `AppTheme.light` / `AppTheme.dark`, and mounts `HomeScreen`.

## 2. Theme & Motion Tokens (`lib/theme/`)
- `design_tokens.dart`: **CUSTOMIZE** brand seed colors (`primarySeed`, `secondarySeed`), spacing scale, corner radii, player mouth preview size, timeline dimensions, and `minTouchTarget = 48.0` dp.
- `motion_tokens.dart`: **CUSTOMIZE** non-lip-sync UI transition durations and curves (`effectiveShort`, `effectiveMedium`), returning `Duration.zero` when `reduceMotion` is enabled. Never used on mouth-shape changes.
- `app_theme.dart`: Builds Material 3 light/dark themes from `DesignTokens` and enforces `>= 48x48 dp` minimum touch targets on buttons and icons.

## 3. Viseme & Approach A Configuration (`lib/config/`)
- `viseme_catalog.dart`: **CUSTOMIZE** the 9 Preston Blair shape definitions (`id`, `label`, `description`, `exampleWords`, `assetPath`, `timelineColor`), supported frame rates (`24`, `30`), dBFS floor (`minDbFloor = -50.0`), openness thresholds (`0.15`, `0.40`, `0.70`), minimum hold (`defaultHoldFrames = 2`), anticipation (`defaultAnticipationFrames = 1`), and Approach A limitation disclosures.

## 4. Data Models (`lib/models/`)
- `viseme_key.dart`: Keyframe pair (`frame`, `visemeId`) with JSON serialization and value equality.
- `lip_sync_session.dart`: Saved project metadata (`id`, `name`, `date`, `fps`, `method`, `audioPath`, `durationMs`, `mouthTrack`) with JSON round-trip methods.
- `app_settings.dart`: User preferences (`defaultFps`, `themeMode`, `reduceMotion`).
- `lesson_card.dart` & `glossary_term.dart`: Immutable educational content models.

## 5. Local Services (`lib/services/`)
- `audio_recorder_service.dart`: Enforces explicit speaker consent + Android `RECORD_AUDIO` runtime permission (including `permanentlyDenied` -> `openAppSettings()` recovery), records 44.1 kHz mono WAV files into `getApplicationDocumentsDirectory()/recordings/`, and streams live dBFS readings.
- `audio_import_service.dart`: Picks existing `.wav` clips via `file_picker`, validates RIFF/WAVE header bytes, and copies them into `getApplicationDocumentsDirectory()/imports/`.
- `amplitude_analyzer_service.dart`:
  - `frameForPosition(position, fps)`: Rubric formula `(position.inMilliseconds * fps) ~/ 1000` (`floor(time_seconds * fps)`).
  - `analyzeAmplitudes(...)`: Normalizes dBFS, picks per-frame peak openness, applies `>= 2`-frame anti-flapping holds, compresses keyframes, shifts earlier by `1` frame of anticipation, and deduplicates frame-0 collisions.
  - `extractWavDataFromBytes(...)`: Pure RIFF/WAVE chunk parser supporting 8/16/24/32-bit PCM and 32-bit float WAV files at any sample rate/channel count.
- `session_storage_service.dart`: Atomic JSON persistence (`sessions.json` in `getApplicationDocumentsDirectory()`) supporting load, add, rename, and delete (with audio file cleanup).
- `settings_service.dart`: Reads/writes `AppSettings` in `shared_preferences`.
- `export_service.dart`: Sanitizes filenames, computes frame hold durations, and builds/shares **CSV**, **JSON**, and multi-page **PDF** dope sheets (`share_plus` + `printing`).

## 6. Screens & Reusable Widgets (`lib/screens/`, `lib/widgets/`)
- `screens/home_screen.dart`: Bottom navigation shell (`Projects`, `Learn`, `Settings`), recording timer/meter, consent toggle, 24/30 FPS selector, WAV import, session list, and settings controls.
- `screens/lip_sync_player_screen.dart`: `just_audio` playback engine driving the mouth preview, frame counter, scrub slider, `-1/+1` frame step buttons, `0.5x` slow-mo, A–B loop selection (`setClip` + `LoopMode.one`), live 24/30 FPS switcher, and timeline from `positionStream`.
- `screens/export_screen.dart`: `24`/`30` FPS exposure-sheet preview table + CSV, JSON, Share PDF, and Print/Save PDF actions.
- `screens/learn_screen.dart`: 5 lip-sync lessons with animator tips.
- `screens/mouth_chart_screen.dart`: Interactive 9-shape Preston Blair grid with enlarged visual/text detail dialogs (no audio playback).
- `screens/glossary_screen.dart`: 7 core animation lip-sync definitions with examples.
- `widgets/viseme_avatar.dart`: Instant-switching (`gaplessPlayback: true`) mouth renderer with labeled fallback UI if an asset file is missing.
- `widgets/viseme_timeline.dart`: Horizontally scrollable color-coded exposure timeline with frame ruler, A–B loop region overlay, moving playhead, and tap/drag-to-seek.
- `widgets/approach_limits_card.dart`: Reusable Approach A method, limitations, and local-only privacy disclosure card.

## 7. Android Build Config & Tests (`android/`, `test/`)
- `android/build.gradle.kts`: **CUSTOMIZE** `minPluginCompileSdk = 36` if a future Flutter plugin requires a newer Android compile SDK.
- `test/amplitude_analyzer_service_test.dart`: Unit tests for `floor(time_seconds * fps)`, dBFS openness tiers, 2-frame hold smoothing, anticipation deduplication, and WAV PCM byte extraction.
- `test/session_storage_service_test.dart`: JSON round-trip, rename, and delete unit tests.
- `test/export_service_test.dart`: Filename sanitization, CSV, JSON, and `%PDF` generation unit tests.
- `test/education_screens_test.dart`: Widget tests for the 9-shape Mouth Chart, 5 Learn Mode lessons, and 7 Glossary terms.
