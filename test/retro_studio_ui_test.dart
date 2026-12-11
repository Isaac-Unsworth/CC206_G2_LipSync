import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/config/viseme_catalog.dart';
import 'package:lipsync_assistant/main.dart';
import 'package:lipsync_assistant/models/lip_sync_session.dart';
import 'package:lipsync_assistant/models/viseme_key.dart';
import 'package:lipsync_assistant/screens/export_screen.dart';
import 'package:lipsync_assistant/screens/glossary_screen.dart';
import 'package:lipsync_assistant/screens/home_screen.dart';
import 'package:lipsync_assistant/theme/app_theme.dart';
import 'package:lipsync_assistant/theme/design_tokens.dart';
import 'package:lipsync_assistant/widgets/retro_studio_widgets.dart';
import 'package:lipsync_assistant/widgets/viseme_timeline.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Modern Studio UI, Tonal Surfaces & Accessibility Tests', () {
    test(
      'VisemeCatalog uses 9 distinct studio colors (1-color-per-viseme)',
      () {
        final uniqueColors = VisemeCatalog.shapes
            .map((s) => s.timelineColor.toARGB32())
            .toSet();
        expect(VisemeCatalog.shapes.length, 9);
        expect(uniqueColors.length, 9);

        for (final shape in VisemeCatalog.shapes) {
          expect(VisemeTimeline.compactBadgeForViseme(shape.id), isNotEmpty);
        }
      },
    );

    test('AppTheme Cream Light locks warm tonal palette with dynamicColor disabled and zero Material purple bleed', () {
      expect(AppTheme.dynamicColor, isFalse);

      final light = AppTheme.light();
      final cs = light.colorScheme;

      // Exact Cream Light tonal surface & warm-neutral text tokens.
      expect(light.scaffoldBackgroundColor, const Color(0xFFF4EFE8));
      expect(cs.surface, const Color(0xFFFFFFFF));
      expect(cs.surfaceContainer, const Color(0xFFFFFFFF));
      expect(cs.surfaceContainerHigh, const Color(0xFFEBE4DA));
      expect(cs.surfaceContainerHighest, const Color(0xFFEBE4DA));
      expect(cs.outlineVariant, const Color(0xFFE5DDD3));
      expect(cs.outline, const Color(0xFF8C8278));
      expect(cs.onSurface, const Color(0xFF1C1917));
      expect(cs.onSurfaceVariant, const Color(0xFF6B625A));
      expect(cs.primary, const Color(0xFFF97316));
      expect(cs.onPrimary, Colors.white);
      expect(cs.primaryContainer, const Color(0xFFFDE8D8));
      expect(cs.onPrimaryContainer, const Color(0xFFEA580C));
      expect(cs.surfaceTint, Colors.transparent);

      // Ensure zero Material 3 baseline purple/lavender hex values exist.
      final forbiddenM3Purples = <Color>{
        const Color(0xFF6750A4),
        const Color(0xFFF3EDF7),
        const Color(0xFFECE6F0),
        const Color(0xFFFEF7FF),
        const Color(0xFFDED8E1),
        const Color(0xFFD0BCFF),
        const Color(0xFFEADDFF),
        const Color(0xFFE8DEF8),
        const Color(0xFF49454F),
      };
      final inspectedColors = <Color>[
        cs.primary,
        cs.onPrimary,
        cs.primaryContainer,
        cs.onPrimaryContainer,
        cs.primaryFixed,
        cs.onPrimaryFixed,
        cs.secondary,
        cs.onSecondary,
        cs.secondaryContainer,
        cs.onSecondaryContainer,
        cs.secondaryFixed,
        cs.onSecondaryFixed,
        cs.surface,
        cs.onSurface,
        cs.surfaceDim,
        cs.surfaceBright,
        cs.surfaceContainerLowest,
        cs.surfaceContainerLow,
        cs.surfaceContainer,
        cs.surfaceContainerHigh,
        cs.surfaceContainerHighest,
        cs.onSurfaceVariant,
        cs.outline,
        cs.outlineVariant,
        cs.inverseSurface,
        cs.onInverseSurface,
        cs.inversePrimary,
      ];
      for (final color in inspectedColors) {
        expect(forbiddenM3Purples.contains(color), isFalse);
      }

      // Unchecked Checkbox in Light Mode has 1.5dp #A89F95 border on #FFFFFF fill.
      final uncheckedFill = light.checkboxTheme.fillColor?.resolve(const {});
      final uncheckedSide = light.checkboxTheme.side is WidgetStateBorderSide
          ? (light.checkboxTheme.side as WidgetStateBorderSide).resolve(
              const {},
            )
          : light.checkboxTheme.side;
      expect(uncheckedFill, const Color(0xFFFFFFFF));
      expect(uncheckedSide?.color, const Color(0xFFA89F95));
      expect(uncheckedSide?.width, 1.5);

      // Espresso Dark remains completely preserved.
      final dark = AppTheme.dark();
      expect(dark.scaffoldBackgroundColor, const Color(0xFF141210));
      expect(dark.colorScheme.surfaceContainerHighest, const Color(0xFF1E1B18));
      expect(dark.colorScheme.surfaceContainerLow, const Color(0xFF282420));
      expect(dark.colorScheme.onPrimary, Colors.white);
    });

    testWidgets(
      'AppTheme Cream Light & Espresso Dark enforce white-on-orange, Title Case, LED meter tokens, and >= 48x48 dp targets',
      (tester) async {
        final light = AppTheme.light();
        int selectedFps = 24;

        await tester.pumpWidget(
          MaterialApp(
            theme: light,
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Column(
                    children: [
                      RetroBigPillButton(
                        label: 'Record WAV',
                        icon: Icons.mic_rounded,
                        variant: RetroStyleVariant.orange,
                        onPressed: () {},
                      ),
                      RetroBigPillButton(
                        label: 'Import WAV Clip',
                        variant: RetroStyleVariant.peach,
                        onPressed: () {},
                      ),
                      RetroBigPillButton(
                        label: 'Export JSON Track',
                        variant: RetroStyleVariant.outlined,
                        onPressed: () {},
                      ),
                      RetroFpsPillSelector(
                        selectedFps: selectedFps,
                        onChanged: (fps) => setState(() => selectedFps = fps),
                      ),
                      const StudioAudioLevelMeter(
                        normalizedLevel: 0.6,
                        isRecording: false,
                      ),
                      RetroCircleIconButton(
                        icon: Icons.volume_up_rounded,
                        tooltip: 'Mute Audio',
                        variant: RetroStyleVariant.orange,
                        onPressed: () {},
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        // Verify Title Case preservation and >= 48x48 dp touch heights.
        for (final label in [
          'Record WAV',
          'Import WAV Clip',
          'Export JSON Track',
        ]) {
          expect(find.text(label), findsOneWidget);
          final size = tester.getSize(
            find.ancestor(
              of: find.text(label),
              matching: find.byType(ElevatedButton),
            ),
          );
          expect(
            size.height,
            greaterThanOrEqualTo(DesignTokens.minTouchTarget),
          );
          expect(size.width, greaterThanOrEqualTo(DesignTokens.minTouchTarget));
        }

        // Verify crisp white text on primary filled orange button and #1C1917 on Import WAV Clip.
        final recordText = tester.widget<Text>(find.text('Record WAV'));
        expect(recordText.style?.color, Colors.white);
        final importText = tester.widget<Text>(find.text('Import WAV Clip'));
        expect(importText.style?.color, const Color(0xFF1C1917));

        // Verify non-interactive audio level meter has no draggable Slider.
        expect(find.byType(Slider), findsNothing);

        // Verify segmented FPS control switches cleanly and meets 48dp height.
        expect(find.text('24 fps'), findsOneWidget);
        expect(find.text('30 fps'), findsOneWidget);
        expect(
          tester.getSize(find.byType(RetroFpsPillSelector)).height,
          greaterThanOrEqualTo(DesignTokens.minTouchTarget),
        );
        await tester.tap(find.text('30 fps'));
        await tester.pumpAndSettle();
        expect(selectedFps, 30);

        final circleSize = tester.getSize(find.byType(RetroCircleIconButton));
        expect(
          circleSize.width,
          greaterThanOrEqualTo(DesignTokens.minTouchTarget),
        );
        expect(
          circleSize.height,
          greaterThanOrEqualTo(DesignTokens.minTouchTarget),
        );
      },
    );

    testWidgets(
      'HomeScreen renders clean header, 00:00:00 timer, >= 120px dock scroll padding, Learn Hub, and Settings segmented controls',
      (tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Mimic'), findsOneWidget);
        expect(find.text('Lip-Sync Studio'), findsOneWidget);
        expect(find.text('00:00:00'), findsOneWidget);
        expect(find.text('New Session'), findsOneWidget);
        expect(find.text('Record WAV'), findsOneWidget);
        expect(find.text('Import WAV Clip'), findsOneWidget);
        expect(find.text('Acoustic Envelope Analysis'), findsOneWidget);

        // Ensure ListView has >= 120px bottom clearance for the floating dock.
        final listView = tester.widget<ListView>(find.byType(ListView));
        final resolvedPadding = listView.padding!.resolve(TextDirection.ltr);
        expect(resolvedPadding.bottom, greaterThanOrEqualTo(120.0));

        // Navigate to Learn Hub via floating dock.
        await tester.tap(find.text('Learn'));
        await tester.pumpAndSettle();
        expect(find.text('Learn Hub'), findsOneWidget);
        expect(find.text('Terms and Uses'), findsOneWidget);
        expect(find.text('ANIMATOR GUIDES'), findsOneWidget);
        expect(find.text('Learn Mode (5 Lessons)'), findsOneWidget);
        expect(find.text('9-Shape Mouth Chart'), findsOneWidget);
        expect(find.text('Lip-Sync Glossary'), findsOneWidget);

        // Navigate to Settings via floating dock.
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Cream Light'), findsOneWidget);
        expect(find.text('Espresso Dark'), findsOneWidget);
        expect(find.text('System'), findsOneWidget);
        expect(find.text('Reduced Motion'), findsOneWidget);
        expect(find.text('KNOWN METHOD LIMITATIONS'), findsOneWidget);
      },
    );

    testWidgets(
      'GlossaryScreen RetroSearchPillBar filters and clears terms cleanly',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light(), home: const GlossaryScreen()),
        );

        expect(find.text('Lip-Sync Glossary'), findsOneWidget);
        expect(find.text('Viseme'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'anticip');
        await tester.pumpAndSettle();

        expect(find.text('Anticipation'), findsOneWidget);
        expect(find.text('Viseme'), findsNothing);

        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();

        expect(find.text('Viseme'), findsOneWidget);
      },
    );

    testWidgets(
      'Curved VisemeTimeline and pill scrollbar emit seek timestamps',
      (tester) async {
        Duration? lastSeek;
        const track = [
          VisemeKey(frame: 0, visemeId: 'rest'),
          VisemeKey(frame: 4, visemeId: 'e'),
          VisemeKey(frame: 8, visemeId: 'wide_ai'),
          VisemeKey(frame: 14, visemeId: 'o'),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Center(
                child: VisemeTimeline(
                  mouthTrack: track,
                  position: const Duration(milliseconds: 200),
                  duration: const Duration(seconds: 3),
                  fps: 24,
                  onSeek: (pos) => lastSeek = pos,
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        await tester.pump();
        expect(lastSeek, isNotNull);
        expect(lastSeek!.inMilliseconds, greaterThan(200));

        lastSeek = null;
        await tester.tap(find.byType(VisemeTimeline));
        await tester.pump();
        expect(lastSeek, isNotNull);
      },
    );

    testWidgets(
      'ExportScreen renders Title Case exposure table and primary/tonal/outlined export actions',
      (tester) async {
        final session = LipSyncSession(
          id: 'demo-1',
          name: 'Studio Take 1',
          date: DateTime(2026, 12, 10),
          fps: 24,
          method: VisemeCatalog.approachLabel,
          audioPath: '',
          durationMs: 1000,
          mouthTrack: const [
            VisemeKey(frame: 0, visemeId: 'rest'),
            VisemeKey(frame: 5, visemeId: 'wide_ai'),
            VisemeKey(frame: 12, visemeId: 'o'),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: ExportScreen(session: session),
          ),
        );

        expect(find.text('Dope Sheet'), findsOneWidget);
        expect(find.text('Share PDF Dope Sheet'), findsOneWidget);
        expect(find.text('Export CSV Table'), findsOneWidget);
        expect(find.text('Export JSON Track'), findsOneWidget);
      },
    );

    testWidgets(
      'MimicSplashScreen plays brief startup warmup and hands off cleanly to HomeScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(const LipSyncAssistantApp());
        await tester.pump();

        // Splash screen renders Mimic branding and warmup cue initially.
        expect(find.text('Mimic'), findsOneWidget);
        expect(find.text('2D Lip-Sync & Dope Sheet Studio'), findsOneWidget);

        // Advance past DesignTokens.splashDuration + AnimatedSwitcher transition.
        await tester.pump(DesignTokens.splashDuration);
        await tester.pump(const Duration(milliseconds: 350));

        // App automatically lands on the main HomeScreen Studio Projects view.
        expect(find.text('Lip-Sync Studio'), findsOneWidget);
        expect(find.text('Record WAV'), findsOneWidget);
      },
    );
  });
}
