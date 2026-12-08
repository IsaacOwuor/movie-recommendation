// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:next_reel/main.dart';

void main() {
  testWidgets('shows the movie search experience', (WidgetTester tester) async {
    await tester.pumpWidget(const NextReelApp());

    expect(find.text('One good movie\nleads to another.'), findsOneWidget);
    expect(find.text('A movie you loved'), findsOneWidget);
    expect(find.text('Connect your free TMDB key to search movies.'), findsOneWidget);
  });

  testWidgets('API key sheet opens and dismisses without errors', (tester) async {
    await tester.pumpWidget(const NextReelApp());
    await tester.tap(find.byTooltip('TMDB API key settings'));
    await tester.pumpAndSettle();

    expect(find.text('Connect to TMDB'), findsOneWidget);

    await tester.drag(find.byType(BottomSheet), const Offset(0, 800));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
