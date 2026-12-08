import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/config/viseme_catalog.dart';
import 'package:lipsync_assistant/screens/glossary_screen.dart';
import 'package:lipsync_assistant/screens/learn_screen.dart';
import 'package:lipsync_assistant/screens/mouth_chart_screen.dart';

void main() {
  group('Educational Features Widget Tests', () {
    testWidgets(
      'MouthChartScreen displays 9 Preston Blair shapes and detail dialog',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: MouthChartScreen()));

        expect(VisemeCatalog.shapes.length, 9);
        expect(find.text('Rest / etc.'), findsOneWidget);
        expect(find.text('A/I'), findsOneWidget);

        // Scroll M/B/P into view in the 800x600 test viewport, then tap it.
        await tester.ensureVisible(find.text('M/B/P'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('M/B/P'));
        await tester.pumpAndSettle();

        expect(find.text('Example Words'), findsOneWidget);
        expect(find.textContaining('(m)an'), findsOneWidget);
      },
    );

    testWidgets('LearnScreen renders all 5 lip-sync lessons', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: LearnScreen()));
      expect(LearnScreen.lessons.length, 5);
      expect(find.textContaining('1. Mouth Shapes'), findsOneWidget);
      expect(find.textContaining('2. Phonemes vs. Visemes'), findsOneWidget);
    });

    testWidgets('GlossaryScreen includes all 7 rubric terms', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: GlossaryScreen()));
      expect(GlossaryScreen.terms.length, 7);
      expect(find.text('Viseme'), findsOneWidget);
      expect(find.text('Phoneme'), findsOneWidget);
    });
  });
}
