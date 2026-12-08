# AGENTS.md — CC206 Flutter Lip Sync Assistant

## Mission and hard constraints

Build and maintain the course Lip Sync Assistant as a Flutter/Dart Android app (`CC206_<GroupNo>_LipSync`). Read `CC-206-Midterm-Practical-Exam-Lip-Sync-Assistant-App-Group.pdf`, this file, `.skills/flutter-lipsync-build/SKILL.md`, and `docs/DESIGN_CUSTOMIZATION.md` before changing code. Preserve the existing project and its useful work. Never migrate the app to native Kotlin, Java, Jetpack Compose, or a web app.

Target a reliable, polished class-demo MVP on real Android hardware:
- **Required flow:** confirm speaker consent & microphone permission → record WAV audio (with timer) or import an existing audio clip → analyze with **Approach A (Amplitude-based)** at 24 or 30 fps → play/pause, scrub, slow-mo (0.5x), and loop a selection with a synced mouth preview, timeline playhead, and `floor(time_seconds * fps)` frame number → save and reopen sessions locally → export CSV / JSON / PDF dope sheets → teach lip sync via Learn Mode, Interactive Mouth Chart, and Glossary.
- **Viseme standard:** Use the **Standard Preston Blair–style 9-shape chart** (`A/I`, `E`, `O`, `U`, `M/B/P`, `F/V`, `L`, `W/Q`, `Rest / etc.`) backed by the group's 9 matching original PNG drawings from `Mouth Original ARt/` copied into `assets/visemes/default/`. Do not generate AI mouth artwork or include uncredited images.
- **Analysis approach & honesty:** Use **Approach A (Amplitude-based)** only. Sample loudness over time (e.g., ~33 ms intervals / WAV PCM), map normalized dBFS levels to mouth openness (`Rest / etc.`, `E`/`U`, `O`, `A/I`), apply a minimum **2-frame hold** (anti-flapping) and **1–2 frame anticipation** shift, and state the method and its limitations (cannot distinguish vowels like O vs. E, cannot detect M/B/P closures, F/V, or L, and background noise opens the mouth) both **in-app** (Analyze / About screen) and in `README.md`.
- **Privacy & local-only rule:** Do not add cloud speech analysis, upload audio, API keys, accounts, analytics, or a backend. Require both Android microphone permission (handling "denied" cleanly) and an explicit in-app **speaker consent** confirmation before starting a recording.
- **Academic integrity:** AI coding assistance is allowed only if the group understands and can explain every file, records every use in `AI_USE_LOG.md` and Section 12 of the printed form, and has balanced per-member contributions visible in Git history. Do not copy another group's or online project.

## Work autonomously, but keep the loop reviewable

When asked to build, finish, or repair the app, handle the complete requested outcome in dependency order; do not stop for approval after every feature. Start with a brief plan and any material blockers, then continue through implementation and verification in the current project. Give progress updates at meaningful milestones, not for every file.

1. Inspect the project tree, `pubspec.yaml`, existing tests, assets, and assignment brief. Identify the current state and preserve working code.
2. Translate the requested outcome into acceptance checks using the rubric checklist below.
3. Implement in small vertical slices that compile and run. Keep architecture straightforward (`screens`, `widgets`, `models`, `services`, `config`, `theme`).
4. After each slice, format changed Dart files (`dart format`), run `flutter analyze`, and run relevant tests (`flutter test`). Add focused unit/widget tests for frame math, amplitude smoothing/anticipation, session serialization, and dope sheet export formatting. Try at most three meaningfully different repair cycles per blocker; then report the exact blocker and evidence instead of looping endlessly.
5. Before finishing, review the diff for accidental deletions, cloud/network calls, hardcoded secrets, fake/unfinished features, and regressions. Confirm every acceptance check against actual tool output.
6. Report what changed, files to customize, commands/checks actually run, results, physical-phone checks needed, and known limitations. Never claim a physical-device test or release build that did not actually happen.

Do not ask routine questions that can be resolved from the brief or existing code. Pause and ask only when blocked by missing essential information/device access, a destructive or hard-to-reverse change, replacing user-authored assets, adding a paid/cloud service, changing the required platform/language, exposing credentials, or a material architecture/dependency decision outside this scope. Do not commit, push, publish, or delete user data unless directly requested.

## Permissions and packages

Use the least access that supports the task: workspace access only. Ask before operating outside the project. Never install unverified plugins, expose secrets, or run destructive commands.

Before adding a dependency, verify its `pub.dev` status, SDK compatibility, and open-source license, and record **package name, version, purpose, and license** in `README.md` (and Section 12 of the printed form). Prefer the verified course packages:
- Core & audio: `record`, `just_audio`, `permission_handler`, `path_provider`, `shared_preferences`, `file_picker`
- Export & UI extras: `csv`, `pdf`, `printing`, `share_plus` (and `audio_waveforms` if needed for waveform display)
- **Avoid:** `hive` (unmaintained—do not use), `vosk_flutter`, and `whisper_flutter_new`.

Explain any dependency that introduces Android permissions or native manifest/Gradle configuration (such as `RECORD_AUDIO` in `android/app/src/main/AndroidManifest.xml`).

## Rubric acceptance checklist

- **Recording & Consent:** Android microphone permission requested (`RECORD_AUDIO`) with clear allow/denied handling; explicit speaker consent toggle checked before recording; start/stop WAV recording and elapsed timer work.
- **Import Audio:** User can pick an existing audio clip via `file_picker`, copy it to app-owned storage, and analyze it through the same pipeline.
- **Analysis (Approach A):** Produces a timed Preston Blair 9-shape viseme track from WAV/amplitude samples with ≥ 2-frame hold smoothing and 1–2 frame anticipation; progress indicator shown; Approach A method and limits displayed in-app and in `README.md`.
- **Preview & Playback:** Play/pause, seek/scrub, slow-motion (`0.5x`), and loop selection (`setClip` + `LoopMode.one`) drive the mouth preview, timeline playhead, and frame counter from the same actual audio position (`positionStream`) with no visible drift and instant frame-accurate switching (no slow cross-fade).
- **Timeline & Frames:** Scrollable/readable viseme key blocks with consistent 1-color-per-viseme colors and moving playhead; selectable `24` or `30` fps; frame number uses `frame = floor(time_seconds * fps)` (`(position.inMilliseconds * fps) ~/ 1000`) and is unit-tested.
- **Save / Load Sessions:** Copies audio into `getApplicationDocumentsDirectory()` (`path_provider`) and persists session metadata (`name`, `date`, `fps`, `method`, `audioPath`, `mouthTrack`) as local JSON so sessions reopen reliably after app restart. Use `shared_preferences` only for small settings (e.g., default fps, dark/light theme, reduced motion).
- **Educational Features:**
  - **Interactive Mouth Chart:** Grid of all 9 Preston Blair shapes; tapping a shape shows it enlarged with its description and example words (**visual/text guide only—no audio playback in the mouth chart**).
  - **Learn Mode:** Short lesson cards explaining (1) mouth shapes/visemes, (2) phonemes vs. visemes, (3) timing & anticipation (1–2 frames early), (4) holds & avoiding "mouth flapping", and (5) consonant emphasis (`M/B/P` must fully close).
  - **Glossary:** Clear definitions for `viseme`, `phoneme`, `key`, `hold`, `anticipation`, `exposure sheet`, and `frame rate`.
- **Innovation / Export Features:** Dope sheet preview (`24`/`30` fps) and export/share in **CSV**, **JSON**, and **PDF** (`csv`, `pdf` + `printing`, `share_plus`).
- **UI/UX & Accessibility:** Consistent colors, typography, and navigation (`Projects`, `Learn`, `Settings` or equivalent clear flows); large readable mouth preview and frame number; loading/error/permission-denied feedback; minimum **`48 × 48 dp` touch targets** on interactive controls.
- **Delivery & Team Readiness:**
  - Initialize Git (`CC206_<GroupNo>_LipSync`) with regular, balanced per-member commits.
  - Maintain `AI_USE_LOG.md` and `README.md` (approach, limits, 9-shape chart mapping, features, screenshots, build steps, privacy note, package license table).
  - Verify `flutter build apk --release` and test on a real Android phone before recording the 3–5 minute demo video (`CC206_<GroupNo>_LipSync_Demo.mp4`).
  - Submit only the **three required items** by **December 10, 2026**: GitHub repo link, demo video (Google Classroom `uxaaxvhb`), and printed, signed exam document.

## Readable code and comments

Write straightforward, idiomatic Dart that every group member can explain. Keep screens, widgets, models, services, theme, and configuration cleanly separated without over-engineering.

Add block-level comments: document each important class/service and public method, and explain non-obvious algorithms (dBFS normalization, 2-frame hold smoothing, 1–2 frame anticipation, `floor(time_seconds * fps)`), permission/storage/audio lifecycle decisions, and rubric-specific formulas. Where a value or block is intended for customization, use a clear `CUSTOMIZE:` comment telling the user what to change and what effect it has. Keep trivial one-line statements uncommented. Maintain a short `docs/CODE_TOUR.md` with file responsibilities and a customization map.

## Customization must remain easy

Maintain one clear source of truth for:
- Theme colors, typography, corner radii, spacing, and `minTouchTarget = 48.0` (`lib/theme/app_theme.dart`, `lib/theme/design_tokens.dart`).
- Non-lip-sync motion durations/curves and reduced-motion behavior (`lib/theme/motion_tokens.dart`).
- Preston Blair 9-shape labels, descriptions, example words, timeline colors, amplitude thresholds, smoothing/anticipation defaults, and asset paths (`lib/config/viseme_catalog.dart`).
- Original 9 mouth PNGs under `assets/visemes/default/`, registered in `pubspec.yaml`.

Mouth transitions during playback/scrubbing must switch instantly on the frame (no slow cross-fade). Motion tokens customize navigation, cards, and UI transitions only, and must respect reduced motion.

## Definition of done

A requested feature is done only when its visible behavior is implemented, error/empty/permission states are handled, `dart format`, `flutter analyze`, and `flutter test` pass (or an exact blocker is documented), code and tests are reviewable, and the group can locate, customize, and explain every part of the app.
