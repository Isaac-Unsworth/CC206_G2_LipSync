# Mimic — Code Tour & Customization Map

Use this guide so every team member can explain each file's responsibility and customize visuals or Acoustic Envelope Analysis (Approach A) tuning from a single source of truth.

## 1. Entry Point & Startup Splash (`lib/main.dart`, `lib/screens/mimic_splash_screen.dart`)
- `main.dart`: Initializes Flutter bindings, loads saved `AppSettings` (`defaultFps`, `themeMode` defaulting to `ThemeMode.light` Cream Light, `reduceMotion`) via `SettingsService`, applies `AppTheme.light` / `AppTheme.dark`, plays the brief `MimicSplashScreen` warmup on cold start, and transitions into `HomeScreen`.
- `screens/mimic_splash_screen.dart`: **CUSTOMIZE** `_warmupFrames` or `DesignTokens.splashDuration` (`1250 ms`) to adjust the brief `"Mi-mic!"` startup mascot animation (uses the group's original Preston Blair mouth PNGs, respects `reduceMotion`, and supports tap-to-skip).

## 2. Theme, Fonts & Motion Tokens (`lib/theme/`, `assets/fonts/`)
- `design_tokens.dart`: **CUSTOMIZE** the high-contrast warm **Cream Light** (`creamCanvas = #F4EFE8`, `creamCard = #FFFFFF`, `creamInset = #EBE4DA`, `lightHairline = #E5DDD3`, `espressoInk = #1C1917`, `mutedStone = #6B625A`, `lightPlaceholder = #8C8278`, `peachSoft = #FDE8D8` + `orangeDeep = #EA580C`, `lightMeterBorder = #DDD4C8`, `lightMeterInactiveBar = #D4C9BC`, `lightCheckboxBorder = #A89F95`) & **Espresso Dark** (`darkCanvas = #141210`, `darkCard = #1E1B18`, `darkInset = #282420`, `darkHairline = rgba(255, 255, 255, 0.08)`) surfaces, `#F97316` Studio Orange accent, bundled offline font families (`PlusJakartaSans`, `JetBrainsMono`), card/dock shadows, `splashDuration`, `floatingDockScrollClearance = 120.0`, and `minTouchTarget = 48.0` dp.
- `motion_tokens.dart`: **CUSTOMIZE** non-lip-sync UI transition durations and curves (`effectiveShort`, `effectiveMedium`), returning `Duration.zero` when `reduceMotion` is enabled. Never used on mouth-shape changes.
- `app_theme.dart`: Builds the Modern Studio Light (`Cream Light`) and Dark (`Espresso Dark`) Material 3 themes from `DesignTokens` with `dynamicColor = false` and every `ColorScheme.light` slot locked to warm neutrals (zero Material purple bleed), pairing Title/Sentence case hierarchy with white-on-orange primary controls and `>= 48x48 dp` minimum touch targets.

## 3. Viseme & Acoustic Envelope Configuration (`lib/config/`)
- `viseme_catalog.dart`: **CUSTOMIZE** the 9 Preston Blair shape definitions (`id`, `label`, `description`, `exampleWords`, `assetPath`, and the 9-shade Studio `timelineColor` palette), supported frame rates (`24`, `30`), dBFS floor (`minDbFloor = -50.0`), openness thresholds (`0.15`, `0.40`, `0.70`), minimum hold (`defaultHoldFrames = 2`), anticipation (`defaultAnticipationFrames = 1`), display labels (`approachLabel = 'Acoustic Envelope Analysis'`, `approachShortLabel = 'Acoustic Envelope'`), and Approach A limitation disclosures.

## 4. Data Models (`lib/models/`)
- `viseme_key.dart`: Keyframe pair (`frame`, `visemeId`) with JSON serialization and value equality.
- `lip_sync_session.dart`: Saved project metadata (`id`, `name`, `date`, `fps`, `method`, `audioPath`, `durationMs`, `mouthTrack`) with JSON round-trip methods.
- `app_settings.dart`: User preferences (`defaultFps`, `themeMode`, `reduceMotion`).
- `lesson_card.dart` & `glossary_term.dart`: Immutable educational content models.

## 5. Local Services (`lib/services/`)
- `audio_recorder_service.dart`: Enforces explicit speaker consent + Android `RECORD_AUDIO` runtime permission (including `permanentlyDenied` -> `openAppSettings()` recovery), allocates a fresh per-take `AudioRecorder` at lossless uncompressed 48 kHz mono 16-bit PCM WAV (`autoGain: false`, `echoCancel: false`, `noiseSuppress: false`), polls `getAmplitude()` every ~33 ms into a broadcast stream (avoiding `record`'s single-subscription `onAmplitudeChanged` crash on repeat recordings), and preserves the saved `.wav` file bit-for-bit untouched with zero rewriting or compression.
- `audio_import_service.dart`: Picks existing `.wav` clips via `file_picker`, validates RIFF/WAVE header bytes, and copies them into `getApplicationDocumentsDirectory()/imports/`.
- `amplitude_analyzer_service.dart`:
  - `frameForPosition(position, fps)`: Rubric formula `(position.inMilliseconds * fps) ~/ 1000` (`floor(time_seconds * fps)`).
  - `analyzeAmplitudes(...)`: Normalizes dBFS, picks per-frame peak openness, applies `>= 2`-frame anti-flapping holds, compresses keyframes, shifts earlier by `1` frame of anticipation (configurable in `VisemeCatalog`), and deduplicates frame-0 collisions.
  - `extractWavDataFromBytes(...)` & `calibrateQuietAmplitudes(...)`: Pure read-only RIFF/WAVE chunk parser supporting 8/16/24/32-bit PCM, 32-bit float, and `WAVE_FORMAT_EXTENSIBLE` WAV files with in-memory per-channel DC-offset removal, 60 Hz sub-bass rumble filtering, click-resistant 4-sub-block RMS metering, and SNR-aware speech calibration that preserves `Rest / etc.` during silence without ever modifying the audio file on disk.
- `session_storage_service.dart`: Atomic JSON persistence (`sessions.json` in `getApplicationDocumentsDirectory()`) supporting load, add, rename, and delete (with audio file cleanup).
- `settings_service.dart`: Reads/writes `AppSettings` in `shared_preferences`.
- `export_service.dart`: Sanitizes filenames, computes frame hold durations, and builds/shares **CSV**, **JSON**, and multi-page **PDF** dope sheets (`share_plus` + `printing`).

## 6. Screens & Reusable Widgets (`lib/screens/`, `lib/widgets/`)
- `widgets/retro_studio_widgets.dart`: Reusable Modern Studio UI components — `StudioSurfaceCard` (tonal card with hairline border & diffused shadow), `RetroBigPillButton` (Orange primary with white text, Tonal inset secondary, Hairline outlined), `RetroCircleIconButton`, `StudioSegmentedControl` & `RetroFpsPillSelector`, `RetroSearchPillBar` (divider-free soft pill with orange focus ring), `StudioAudioLevelMeter` (non-interactive 28-bar segmented LED level meter), and `RetroDoubleChevronButton`, all enforcing `>= 48x48 dp` touch targets.
- `screens/home_screen.dart`: Floating white/dark pill bottom-navigation dock (`Projects`, `Learn`, `Settings`), two-line studio header (`Mimic` / `Lip-Sync Studio`, `Learn Hub` / `Terms and Uses`, `Settings` / `Theme & Local Privacy`) + tabular-mono `00:00:00` timer badge, segmented `24 fps`/`30 fps` selector, borderless tinted consent row, LED mic meter, primary/tonal record & import CTAs, searchable session list (`>= 120px` bottom scroll clearance), pastel-badged Learn Hub cards, and segmented Settings controls.
- `screens/lip_sync_player_screen.dart`: `just_audio` playback engine driving the frameless mouth preview, tabular-mono `FRAME` / `TIME` studio readout card, orange scrub slider, mute toggle, `-1 fr`/`+1 fr` steppers, Studio Orange Play/Pause button, `0.5x` slow-mo pill, A–B loop selection (`setClip` + `LoopMode.one`), live 24/30 fps switcher, and Curved Viseme Timeline from `positionStream`.
- `screens/export_screen.dart`: `24`/`30` fps exposure-sheet preview table with tabular-mono numerals + Orange PDF, Print PDF, Tonal CSV, and Hairline Outlined JSON actions.
- `screens/learn_screen.dart`: 5 lip-sync lessons with tinted inset animator tip callouts.
- `screens/mouth_chart_screen.dart`: Interactive 9-shape Preston Blair grid with enlarged visual/text detail dialogs (no audio playback).
- `screens/glossary_screen.dart`: 7 core animation lip-sync definitions with live pill search filtering.
- `widgets/viseme_avatar.dart`: Instant-switching (`gaplessPlayback: true`) mouth renderer with labeled fallback UI if an asset file is missing.
- `widgets/viseme_timeline.dart`: Custom `CustomPainter` Curved Viseme Capsule Timeline with precision arc rail, tangentially rotated 9-color viseme capsules, A–B loop arc highlight, moving playhead pointer, and `< [====] >` tonal pill scrollbar.
- `widgets/approach_limits_card.dart`: Elevated Acoustic Envelope Analysis method accordion with soft orange icon badge, muted amber/terracotta limitations header, Approach A rubric classification footnote, and borderless tinted `Local-Only Privacy` inset callout.

## 7. Android / iOS Build Config & Tests (`android/`, `ios/`, `test/`)
- `android/app/src/main/AndroidManifest.xml` & `ios/Runner/Info.plist`: Configure the installed app display name (`Mimic`) and native microphone/storage permissions.
- `android/build.gradle.kts`: **CUSTOMIZE** `minPluginCompileSdk = 36` if a future Flutter plugin requires a newer Android compile SDK.
- `test/amplitude_analyzer_service_test.dart`: Unit tests for `floor(time_seconds * fps)`, dBFS openness tiers, 2-frame hold smoothing, anticipation deduplication, WAV PCM byte extraction, DC/rumble/click rejection, and SNR-aware quiet/classroom speech calibration.
- `test/audio_recorder_service_test.dart`: Unit tests for multi-take `startRecording`/`stopRecording` stream lifecycle, startup failure recovery, and bit-for-bit untouched lossless WAV preservation.
- `test/session_storage_service_test.dart`: JSON round-trip, rename, and delete unit tests.
- `test/export_service_test.dart`: Filename sanitization, CSV, JSON, and `%PDF` generation unit tests.
- `test/education_screens_test.dart`: Widget tests for the 9-shape Mouth Chart, 5 Learn Mode lessons, and 7 Glossary terms.
- `test/retro_studio_ui_test.dart`: Widget & unit tests for Cream Light & Espresso Dark tonal palettes, `MimicSplashScreen` startup warmup & handoff, white-on-orange primary buttons, segmented controls, non-interactive LED mic meter, `>= 120px` floating-dock scroll padding, `>= 48x48 dp` touch targets, search filtering, Curved `VisemeTimeline` seeking, and `ExportScreen` actions.
