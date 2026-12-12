import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:doculoom/core/theme/app_theme.dart';
import 'package:doculoom/features/onboarding/data/tour_store.dart';
import 'package:doculoom/features/onboarding/presentation/tour_page.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the tour opens once: it is remembered after it was shown', () async {
    expect(await TourStore.seen(), isFalse);
    await TourStore.markSeen();
    expect(await TourStore.seen(), isTrue);
  });

  GoRouter router() => GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
      GoRoute(path: '/tour', builder: (_, _) => const TourPage()),
      GoRoute(
        path: '/passport-photo',
        builder: (_, _) => const Scaffold(body: Text('passport page')),
      ),
      GoRoute(
        path: '/compress-pdf',
        builder: (_, _) => const Scaffold(body: Text('compress page')),
      ),
      GoRoute(
        path: '/signature',
        builder: (_, _) => const Scaffold(body: Text('signature page')),
      ),
    ],
  );

  Future<GoRouter> open(WidgetTester tester, {double width = 400}) async {
    tester.view.physicalSize = Size(width * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final r = router();
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light(), routerConfig: r));
    r.push('/tour');
    await tester.pumpAndSettle();
    return r;
  }

  for (final width in [320.0, 400.0, 900.0]) {
    testWidgets('three screens show photos and signing, PDF tools and office files, at ${width.toInt()} px', (tester) async {
      await open(tester, width: width);
      expect(find.text('Fix photos and sign PDFs'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tour-next')));
      await tester.pumpAndSettle();
      expect(find.text('Merge, edit and compare PDFs'), findsOneWidget);
      expect(find.text('Combine files'), findsOneWidget);
      expect(find.text('Edit a PDF'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tour-next')));
      await tester.pumpAndSettle();
      expect(find.text('Word, Excel and PowerPoint'), findsOneWidget);
      expect(find.text('New Word document'), findsOneWidget);
      expect(find.text('Spreadsheets (Excel and CSV)'), findsOneWidget);
      expect(find.text('Presentations (PowerPoint)'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Get started and Skip close the tour', (tester) async {
    final r = await open(tester);
    await tester.tap(find.byKey(const ValueKey('tour-skip')));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    r.push('/tour');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tour-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tour-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tour-next')));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a tool on a screen opens above the tour, and Back returns to it', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('tour-tool-Compress PDF')));
    await tester.pumpAndSettle();
    expect(find.text('compress page'), findsOneWidget);
    final r = GoRouter.of(tester.element(find.byType(Scaffold).last));
    r.pop();
    await tester.pumpAndSettle();
    expect(find.text('Fix photos and sign PDFs'), findsOneWidget);
  });
}
