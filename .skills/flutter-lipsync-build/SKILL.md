---
name: flutter-lipsync-build
description: Build and maintain the CC 206 Lip Sync Assistant Flutter Android app using the Preston Blair 9-shape viseme chart, Approach A amplitude analysis, local session storage, educational tools, and dope sheet export.
---

# Flutter Lip Sync Assistant Build Workflow

Use this workflow when building, extending, or verifying the CC 206 Lip Sync Assistant app in this repository. Always follow [`AGENTS.md`](../../AGENTS.md), [`docs/DESIGN_CUSTOMIZATION.md`](../../docs/DESIGN_CUSTOMIZATION.md), and the exam specification in `CC-206-Midterm-Practical-Exam-Lip-Sync-Assistant-App-Group.pdf`.

## 1. Non-Negotiable Architecture & Scope

- **Platform:** Flutter / Dart targeting Android (test on a real Android phone with `flutter build apk --release`).
- **Viseme Set:** Standard **Preston Blair–style 9 shapes** (`A/I`, `E`, `O`, `U`, `M/B/P`, `F/V`, `L`, `W/Q`, `Rest / etc.`).
  - Copy/map the 9 matching original drawings from `Mouth Original ARt/` into `assets/visemes/default/`:
    - `Resting_Idle.png` → `rest.png` (`Rest / etc.`)
    - `A,E,I.png` → `wide_ai.png` (`A/I`)
    - `Ee.png` → `e.png` (`E`)
    - `O.png` → `o.png` (`O`)
    - `U.png` → `u.png` (`U`)
    - `B,M,P.png` → `closed_mbp.png` (`M/B/P`)
    - `F,V.png` → `fv.png` (`F/V`)
    - `L.png` → `l.png` (`L`)
    - `Q,W.png` → `wq.png` (`W/Q`)
  - Keep `Mouth Original ARt/` as the raw art archive; register only `assets/visemes/default/` in `pubspec.yaml`.
- **Analysis Approach:** **Approach A (Amplitude-based)** only.
  - Record as WAV (`AudioEncoder.wav`) and sample dBFS amplitude (~33 ms via `onAmplitudeChanged`) or read WAV PCM RMS frames for imported clips.
  - Normalize dBFS: `level = ((db + 50) / 50).clamp(0.0, 1.0)`.
  - Map openness thresholds (`< 0.15` → `Rest / etc.`, `< 0.40` → `E` or `U`, `< 0.70` → `O`, `>= 0.70` → `A/I`).
  - Apply **≥ 2-frame hold smoothing** (prevent mouth flapping) and **1–2 frame anticipation** shift (`max(0, frame - anticipationFrames)`).
  - State Approach A and its limits (cannot separate vowels like O vs. E, cannot detect M/B/P closures, F/V, or L; background noise triggers mouth opening) in the UI and `README.md`.
- **Privacy:** Local-only processing. No cloud APIs, no audio uploads, no hardcoded secrets. Require Android `RECORD_AUDIO` permission (handle denied cleanly) AND an explicit **"Speaker gave consent to be recorded"** checkbox before recording starts.

## 2. Target Project Structure

Organize code cleanly so every team member can explain their files:
- `lib/config/viseme_catalog.dart` — Single source of truth for the 9 Preston Blair shapes (IDs, labels, descriptions, example words, consistent timeline colors, asset paths, amplitude thresholds, smoothing/anticipation constants).
- `lib/theme/design_tokens.dart`, `lib/theme/motion_tokens.dart`, `lib/theme/app_theme.dart` — Colors, spacing, radii, `minTouchTarget = 48.0`, light/dark themes, and non-lip-sync UI motion tokens.
- `lib/models/` — `VisemeKey`, `LipSyncSession`, `LessonCard`, `GlossaryTerm`, `AppSettings`.
- `lib/services/` —
  - `audio_recorder_service.dart` (permission + consent guard, WAV recording, amplitude capture)
  - `audio_import_service.dart` (`file_picker` + copy to app documents directory + WAV PCM amplitude extraction)
  - `amplitude_analyzer_service.dart` (dBFS → openness, ≥ 2-frame hold smoothing, 1–2 frame anticipation)
  - `session_storage_service.dart` (JSON read/write in `getApplicationDocumentsDirectory()`)
  - `settings_service.dart` (`shared_preferences` for default 24/30 fps, theme mode, reduced motion)
  - `export_service.dart` (CSV, JSON, and PDF dope sheet generation + `share_plus` / `printing`)
- `lib/screens/` & `lib/widgets/` —
  - **Projects / Home:** Saved session list (name, length, fps, date), New Session, Import Audio, bottom navigation (`Projects`, `Learn`, `Settings`).
  - **Record / Import:** Mic button, live waveform/meter, elapsed timer, speaker consent checkbox, permission-denied recovery UI, Import Audio button.
  - **Analyze:** Method summary + Approach A limits card, `24` / `30` fps selector, analysis progress indicator.
  - **Lip Sync Player:** Large centered instant-switching mouth preview, prominent `frame = floor(time_seconds * fps)` (`(position.inMilliseconds * fps) ~/ 1000`), current time, play/pause, scrub bar, **0.5x slow-mo** toggle, **loop selection** controls, color-coded viseme timeline with moving playhead, and Export button.
  - **Export Screen:** Preview frame table (`24`/`30` fps) and export/share **CSV**, **JSON**, and **PDF** dope sheets.
  - **Learn Hub:**
    - **Learn Mode (Lessons):** Short cards for mouth shapes/visemes, phonemes vs. visemes, timing & anticipation, holds & avoiding mouth flapping, and consonant emphasis (`M/B/P` full closure).
    - **Interactive Mouth Chart:** Grid of the 9 Preston Blair shapes; tap a shape to view it large with its description and example words (**visual/text guide only — no audio playback**).
    - **Glossary:** Definitions for `viseme`, `phoneme`, `key`, `hold`, `anticipation`, `exposure sheet`, and `frame rate`.
  - **Settings / About:** Default fps (`24`/`30`), light/dark theme, reduced motion, Approach A limits, and local-only privacy notice.

## 3. Package Guardrails

Use only verified `pub.dev` packages and record **name, version, purpose, and license** in `README.md` and Section 12 of the printed form:
- Recommended: `record`, `just_audio`, `permission_handler`, `path_provider`, `shared_preferences`, `file_picker`, `csv`, `pdf`, `printing`, `share_plus` (optional `audio_waveforms`).
- **Do not use:** `hive` (unmaintained), `vosk_flutter`, `whisper_flutter_new`.

## 4. Vertical Slice Implementation Order

1. **Foundation & Config:** Asset setup (`assets/visemes/default/`), `pubspec.yaml`, `AndroidManifest.xml` (`RECORD_AUDIO`), `design_tokens.dart`, `motion_tokens.dart`, `app_theme.dart`, `viseme_catalog.dart`, and core models.
2. **Audio Capture, Import & Analysis:** `audio_recorder_service.dart` (permission + consent), `audio_import_service.dart`, and `amplitude_analyzer_service.dart` (with unit tests for frame math, smoothing, and anticipation).
3. **Persistence & Player:** `session_storage_service.dart` (JSON round-trip tests), `LipSyncPlayerScreen` (`just_audio` playback, scrub, 0.5x slow-mo, loop clip, instant viseme switch, moving timeline playhead, frame display).
4. **Education & Export:** `LearnScreen` (5 lesson cards), `MouthChartScreen` (9 interactive shapes, no audio playback), `GlossaryScreen` (7 terms), and `ExportScreen` (CSV/JSON/PDF dope sheet preview + share/save + export unit tests).
5. **Polish, Docs & Verification:** `48 × 48 dp` touch target audit, `SettingsScreen` / About limits & privacy note, `docs/CODE_TOUR.md`, `AI_USE_LOG.md`, full `README.md` (with screenshots & package licenses), `dart format`, `flutter analyze`, `flutter test`, and `flutter build apk --release` test on a physical Android phone.
