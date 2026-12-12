import 'dart:async';

import '../features/onboarding/data/tour_store.dart';
import 'router.dart';

/// Opens the short tour the first time the app starts, once the first screen is up (a push before that is lost).
Future<void> showTourOnFirstLaunch() async {
  if (await TourStore.seen()) return;
  for (var i = 0; i < 50 && appRouter.routerDelegate.currentConfiguration.isEmpty; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await Future<void>.delayed(const Duration(milliseconds: 600));
  await TourStore.markSeen();
  unawaited(appRouter.push('/tour'));
}
