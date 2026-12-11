# CC206_G2_LipSync — Mimic

MIDTERM PRACTICAL EXAMINATION (GROUP 2) — **Mimic** is a local-only Flutter Android 2D lip-sync and dope-sheet studio that helps animators record lossless dialogue WAV clips (or import existing `.wav` audio), generate **Preston Blair 9-shape** exposure sheets via **Acoustic Envelope Analysis** (*Approach A — amplitude-based*), preview frame-accurate mouth animation, and export CSV / JSON / PDF dope sheets.

## Key Features
- **Playful Studio Startup & Clean Modern UI:** Brief launch warmup screen featuring the group's original Preston Blair mouth artwork mouthing *"Mi-mic!"* (`1.25s`, tap-to-skip, Reduced Motion aware), leading into a warm **Cream Light** (`#F4EFE8` canvas / `#FFFFFF` cards / `#EBE4DA` insets) and **Espresso Dark** (`#141210` canvas / `#1E1B18` cards / `#282420` insets) studio interface.
- **Consent & Lossless Local WAV Capture:** Requires both Android `RECORD_AUDIO` permission (with denied/App-Settings recovery) and an explicit **"Speaker gave consent to be recorded"** confirmation before capturing uncompressed 48 kHz mono 16-bit PCM WAV audio with zero re-encoding, a 28-bar LED loudness meter, and an elapsed timer.
- **WAV Audio Import:** Pick existing `.wav` dialogue clips via `file_picker`; clips are validated (`RIFF`/`WAVE`) and copied into app-owned documents storage (`getApplicationDocumentsDirectory()`).
- **Acoustic Envelope Analysis (`24` or `30` FPS — Spec Approach A):**
  - Read-only in-memory WAV PCM analysis with per-channel DC-offset removal, 60 Hz sub-bass rumble filtering, click-resistant sub-block RMS loudness extraction (~33 ms windows), and SNR-aware quiet-voice calibration.
  - Normalizes dBFS levels via `level = ((db + 50) / 50).clamp(0.0, 1.0)` and maps openness tiers (`< 0.15` -> `Rest / etc.`, `< 0.40` -> `E`, `< 0.70` -> `O`, `>= 0.70` -> `A/I`).
  - Applies a **`>= 2`-frame hold filter** (anti-flapping) and **`1`-frame anticipation** shift.
- **Frame-Accurate Player & Curved Viseme Timeline:**
  - Single-source-of-truth playback sync from `just_audio`'s `positionStream` using `frame = floor(time_seconds * fps)` (`(position.inMilliseconds * fps) ~/ 1000`).
  - Instant frame-accurate mouth switching (zero cross-fade lag), `-1/+1` frame stepping, scrub slider, mute/unmute toggle, **`0.5x` slow-motion**, **A–B loop selection (`setClip` + `LoopMode.one`)**, live `24`/`30` FPS switching, and a custom **Curved Viseme Capsule Timeline** with moving playhead and tonal `< [====] >` pill scrollbar.
- **Dope Sheet Preview & Export:** Preview exposure tables at `24` or `30` FPS and export/share/print **CSV**, **JSON**, and multi-page **PDF** dope sheets.
- **Learn Hub (Terms and Uses):**
  - **Learn Mode:** 5 concise lessons (Mouth Shapes/Visemes, Phonemes vs. Visemes, 1–2 Frame Anticipation, `>= 2`-Frame Holds & Anti-Flapping, and M/B/P Consonant Closures).
  - **Interactive Mouth Chart:** 9-shape Preston Blair visual/text reference grid (no audio playback).
  - **Glossary:** Searchable definitions and examples for `Viseme`, `Phoneme`, `Key`, `Hold`, `Anticipation`, `Exposure Sheet (Dope Sheet)`, and `Frame Rate`.
- **Accessibility & Customization:** Offline `Plus Jakarta Sans` + `JetBrains Mono` tabular typography, Material dynamic color disabled (`dynamicColor = false`), `>= 48 x 48 dp` minimum touch targets, and a `Reduced Motion` option.

## Analysis Method & Honest Limitations (Approach A)
**Mimic** intentionally uses **Acoustic Envelope Analysis** (**Approach A — Amplitude-based**) only:
- **No Vowel Differentiation:** Loudness alone cannot separate vowels with similar volume (such as `O` vs. `E` or `U`).
- **No Consonant / Closure Detection:** Cannot detect silent lip closures (`M/B/P`), teeth-on-lip shapes (`F/V`), tongue lifts (`L`), or tight puckers (`W/Q`)—animators should key these closures manually using the exported dope sheet.
- **Background Noise Sensitivity:** Room noise or mic hiss counts as acoustic energy and can cause the mouth to open during pauses.

## Standard Preston Blair 9-Shape Mapping
Original group drawings from `Mouth Original ARt/` are bundled under `assets/visemes/default/`, each paired with a unique swatch from the 9-shade Studio palette:

| Viseme ID | Chart Label | Studio Swatch | Source Illustration | Runtime Asset Path |
|---|---|---|---|---|
| `rest` | `Rest / etc.` | `#D9A679` (Warm Sand) | `Mouth Original ARt/Resting_Idle.png` | `assets/visemes/default/rest.png` |
| `wide_ai` | `A/I` | `#F97316` (Studio Orange) | `Mouth Original ARt/A,E,I.png` | `assets/visemes/default/wide_ai.png` |
| `e` | `E` | `#FDB377` (Soft Apricot) | `Mouth Original ARt/Ee.png` | `assets/visemes/default/e.png` |
| `o` | `O` | `#D94E28` (Rich Terracotta) | `Mouth Original ARt/O.png` | `assets/visemes/default/o.png` |
| `u` | `U` | `#A63D40` (Warm Mulberry) | `Mouth Original ARt/U.png` | `assets/visemes/default/u.png` |
| `closed_mbp` | `M/B/P` | `#7A8B3B` (Olive Sage) | `Mouth Original ARt/B,M,P.png` | `assets/visemes/default/closed_mbp.png` |
| `fv` | `F/V` | `#3E7C78` (Clay Teal) | `Mouth Original ARt/F,V.png` | `assets/visemes/default/fv.png` |
| `l` | `L` | `#F2A922` (Honey Amber) | `Mouth Original ARt/L.png` | `assets/visemes/default/l.png` |
| `wq` | `W/Q` | `#7B3E57` (Cinnamon Plum) | `Mouth Original ARt/Q,W.png` | `assets/visemes/default/wq.png` |

## Privacy Note (100% Local-Only)
All WAV recordings, imported clips, amplitude calculations, JSON session files, preferences, fonts, and exported dope sheets are bundled or stored **strictly locally on the device** inside `getApplicationDocumentsDirectory()`. No cloud speech APIs, network uploads, runtime font fetches, analytics SDKs, API keys, or user accounts are included.

## Verified Packages (`pub.dev`) & Bundled Offline Font Licenses
| Package / Asset | Version / Source | Purpose | License |
|---|---|---|---|
| `record` | `^5.2.0` | Local lossless PCM WAV recording & live dBFS amplitude polling | BSD-3-Clause |
| `just_audio` | `^0.9.36` | Audio playback, seeking, mute, `0.5x` slow-mo, and `setClip` A–B looping | MIT |
| `permission_handler` | `^11.3.0` | Android `RECORD_AUDIO` runtime permission & App Settings recovery | MIT |
| `path_provider` | `^2.1.2` | App-owned local documents & temporary export directories | BSD-3-Clause |
| `shared_preferences` | `^2.2.2` | Persisting default FPS (`24`/`30`), theme mode, and reduced motion | BSD-3-Clause |
| `file_picker` | `^8.0.0` | Selecting existing `.wav` audio clips from device storage | MIT |
| `csv` | `^6.0.0` | Formatting CSV exposure sheets | MIT |
| `pdf` | `^3.10.8` | Generating multi-page PDF exposure sheets | Apache-2.0 |
| `printing` | `^5.11.1` | Native Android PDF print / save preview | Apache-2.0 |
| `share_plus` | `^8.0.1` | Sharing exported CSV, JSON, and PDF dope sheet files | BSD-3-Clause |
| `Plus Jakarta Sans` (`.ttf`) | `assets/fonts/PlusJakartaSans-*.ttf` | Offline modern geometric sans-serif headings, labels & body copy | SIL OFL 1.1 (`PlusJakartaSans-OFL.txt`) |
| `JetBrains Mono` (`.ttf`) | `assets/fonts/JetBrainsMono-*.ttf` | Offline tabular monospace timers, frame readouts, FPS & audio specs | SIL OFL 1.1 (`JetBrainsMono-OFL.txt`) |

### Android Native Configuration Notes
- `android/app/src/main/AndroidManifest.xml` sets the installed app name to `Mimic`, declares `android.permission.RECORD_AUDIO` (required by `record`), and declares `android.permission.READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"` fallback for `file_picker`).
- `android/build.gradle.kts` sets `minPluginCompileSdk = 36` via AGP `finalizeDsl` so plugins with older `compileSdk` defaults (such as `file_picker` 8.x targeting API 34) compile cleanly alongside `flutter_plugin_android_lifecycle` (API 36+) without changing `minSdk` or `targetSdk`.

## Screenshots
*(Add real-phone screenshots before final submission, e.g. `docs/screenshots/`)*
- Mimic Startup Screen & Projects / Recorder & Consent Screen
- Synchronized Lip Sync Player (24/30 FPS, 0.5x Slow-Mo, A–B Loop & Timeline)
- Learn Hub (Terms and Uses): 9-Shape Mouth Chart & Learn Mode
- Dope Sheet Preview & CSV / JSON / PDF Export

## Build & Verification Steps
1. Fetch packages:
   ```bash
   flutter pub get
   ```
2. Format, static-analyze, and run unit/widget tests:
   ```bash
   dart format lib test
   flutter analyze
   flutter test
   ```
3. Run on a connected Android device:
   ```bash
   flutter run
   ```
4. Build release APK for physical-phone verification and demo recording:
   ```bash
   flutter build apk --release
   ```
