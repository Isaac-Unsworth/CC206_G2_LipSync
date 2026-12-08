# Lip Sync Assistant: customization map

Use this guide with your team or AI coding assistant and keep actual design/configuration values in one place instead of scattering them through screen code. Adapt filenames to the Flutter project if its structure already differs.

## UI theme

Put global look-and-feel values in `lib/theme/`:

- `app_theme.dart`: Material theme, light/dark color schemes, default text styles, and shared component styling.
- `design_tokens.dart`: app colors, spacing scale, corner radii, border widths, and standard touch-target dimensions (enforce `minTouchTarget = 48.0` dp for all interactive controls).
- Screen files should reference these tokens instead of hard-coding colors or spacing repeatedly.

To restyle the app, edit the tokens and theme first. Keep one color per viseme and reuse that color in the chart, track, and preview labels. Check text contrast and touch sizes on a phone after restyling. If available, provide a simple in-app light/dark theme choice; do not make the core app depend on an unfinished settings screen.

## Motion and animation

Put editable timing and curves in `lib/theme/motion_tokens.dart` (or the project's equivalent): navigation transition duration, button feedback duration, decorative animation curve, and reduced-motion setting. Use Flutter's built-in animation APIs before adding an animation package.

Keep lip-sync transitions separate from decorative UI motion. While audio is playing or the user scrubs, the active mouth shape should switch on the correct key/frame. Do not cross-fade or delay a mouth change enough to create visible sync lag. You may customize button, tab, or screen transitions without changing lip-sync timing. Respect reduced motion.

## Viseme chart, Approach A defaults, and visual packs

Keep the data in one file such as `lib/config/viseme_catalog.dart`. Use the **Standard Preston Blair–style 9-shape chart** (`A/I`, `E`, `O`, `U`, `M/B/P`, `F/V`, `L`, `W/Q`, `Rest / etc.`). Each entry should have a stable ID, display label, short description, example words, timeline color, and asset path. Keep Approach A's normalized dBFS thresholds, minimum hold (`>= 2` frames), and anticipation (`1–2` frames) centralized in the same config or analyzer config so they are easy to tune and explain. Note that the Interactive Mouth Chart displays the enlarged drawing, description, and example words only (no audio playback).

Copy and rename the group's 9 matching original illustrations from `Mouth Original ARt/` into `assets/visemes/default/`:

```text
assets/visemes/default/rest.png        <- Mouth Original ARt/Resting_Idle.png (Rest / etc.)
assets/visemes/default/wide_ai.png     <- Mouth Original ARt/A,E,I.png        (A/I)
assets/visemes/default/e.png           <- Mouth Original ARt/Ee.png           (E)
assets/visemes/default/o.png           <- Mouth Original ARt/O.png            (O)
assets/visemes/default/u.png           <- Mouth Original ARt/U.png            (U)
assets/visemes/default/closed_mbp.png  <- Mouth Original ARt/B,M,P.png        (M/B/P)
assets/visemes/default/fv.png          <- Mouth Original ARt/F,V.png          (F/V)
assets/visemes/default/l.png           <- Mouth Original ARt/L.png            (L)
assets/visemes/default/wq.png          <- Mouth Original ARt/Q,W.png          (W/Q)
```

Keep `Mouth Original ARt/` untouched as your source art folder (the extra 4 consonant drawings in that folder are excluded from the 9-shape runtime bundle). Add `assets/visemes/default/` in `pubspec.yaml`, then verify all 9 asset paths render cleanly. Create alternate character sets as separate folders (for example `assets/visemes/character_2/`) if needed. Since mouth drawings are original group art, credit any external assets if added later and disclose any AI assistance in `AI_USE_LOG.md`.

If an alternate pack is missing a file, show a clear fallback labelled with the viseme ID rather than failing silently.

## Suggested customization controls

Once the required record/import → Approach A track → playback (with slow-mo/loop) → save/reopen → learn/export path works, the Settings screen can expose:

- Light/dark theme toggle.
- Default frame rate (`24` or `30` fps), while keeping `0.5x` slow-mo and loop selection directly on the Player screen.
- Reduced-motion option for non-lip-sync UI animations.
- Optional About / Privacy / Approach A Limits summary.

Do not make the mouth track calculation depend on decoration settings. Persist settings separately from saved audio sessions. Avoid adding more controls than the group can test and explain.

## Prompts for customization

Use these as one request at a time, after the core app is stable:

```text
Restyle the Flutter app using the centralized theme/tokens. Do not change audio, frame, timeline, storage, or permission behavior. Show the diff and tell me which tokens to edit later.
```

```text
Verify all 9 Preston Blair viseme assets under assets/visemes/default/ against lib/config/viseme_catalog.dart. Do not generate artwork; use only the group's drawings and report any missing paths.
```

```text
Make non-lip-sync UI motion configurable with centralized duration/curve tokens and a reduced-motion option. Keep mouth changes synchronized to audio and do not animate them with a lag. Add or update tests and explain how I can change the settings.
```

```text
Audit the code comments. Add brief purpose and CUSTOMIZE comments to important classes, public methods, and non-obvious logic, and update docs/CODE_TOUR.md. Do not add a comment to every simple line or alter behavior.
```
