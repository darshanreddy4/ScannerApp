import 'package:doculoom/core/theme/app_theme.dart';
import 'package:doculoom/features/update/data/update_store.dart';
import 'package:doculoom/features/update/domain/app_update.dart';
import 'package:doculoom/features/update/presentation/update_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements UpdateSource {
  _Source(this.update, {this.installs = true});
  final AvailableUpdate? update;
  final bool installs;
  var checks = 0;
  var installed = 0;

  @override
  Future<AvailableUpdate?> check() async {
    checks++;
    return update;
  }

  @override
  Future<bool> install(AvailableUpdate u) async {
    installed++;
    return installs;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late BuildContext context;
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );
  }

  var clock = DateTime(2026, 12, 14, 9);
  DateTime now() => clock;

  testWidgets('a new version shows the popup, and Update starts the update', (tester) async {
    await pump(tester);
    final source = _Source(const AvailableUpdate(versionCode: 14, immediateAllowed: true));
    var opened = 0;
    final shown = offerUpdate(context, source: source, now: now, openStore: () async => opened++);
    await tester.pumpAndSettle();
    expect(find.text('A new version of Doculoom is ready'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('update-now')));
    await tester.pumpAndSettle();
    expect(await shown, isTrue);
    expect(source.installed, 1);
    expect(opened, 0, reason: 'the store page is only the fallback');
  });

  testWidgets('when Play cannot do the update, the store page opens', (tester) async {
    await pump(tester);
    final source = _Source(const AvailableUpdate(versionCode: 14), installs: false);
    var opened = 0;
    final shown = offerUpdate(context, source: source, now: now, openStore: () async => opened++);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('update-now')));
    await tester.pumpAndSettle();
    await shown;
    expect(opened, 1);
  });

  testWidgets('nothing shows when the app is up to date', (tester) async {
    await pump(tester);
    final source = _Source(null);
    final shown = await offerUpdate(context, source: source, now: now);
    await tester.pumpAndSettle();
    expect(shown, isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Later is respected for three days, then the same version is offered again; a newer one is offered at once', (tester) async {
    await pump(tester);
    clock = DateTime(2026, 12, 14, 9);
    final source = _Source(const AvailableUpdate(versionCode: 14, flexibleAllowed: true));
    var shown = offerUpdate(context, source: source, now: now);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('update-later')));
    await tester.pumpAndSettle();
    await shown;
    expect(source.installed, 0);

    clock = DateTime(2026, 12, 16, 9);
    expect(
      await offerUpdate(context, source: source, now: now),
      isFalse,
      reason: 'two days later it is still left alone',
    );
    expect(find.byType(AlertDialog), findsNothing);

    final newer = _Source(const AvailableUpdate(versionCode: 15, flexibleAllowed: true));
    shown = offerUpdate(context, source: newer, now: now);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'a newer version is not held back');
    await tester.tap(find.byKey(const ValueKey('update-later')));
    await tester.pumpAndSettle();
    await shown;

    clock = DateTime(2026, 12, 20, 9);
    shown = offerUpdate(context, source: newer, now: now);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'after three days it asks again');
    await tester.tap(find.byKey(const ValueKey('update-later')));
    await tester.pumpAndSettle();
    await shown;
  });

  test('UpdateStore only holds a version back for the quiet time', () async {
    const store = UpdateStore();
    final t = DateTime(2026, 1, 1);
    expect(await store.shouldAsk(5, t), isTrue);
    await store.later(5, t);
    expect(await store.shouldAsk(5, t.add(const Duration(days: 2))), isFalse);
    expect(await store.shouldAsk(5, t.add(const Duration(days: 3))), isTrue);
    expect(await store.shouldAsk(6, t), isTrue);
  });
}
