import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../features/update/data/play_update_source.dart';
import '../features/update/presentation/update_prompt.dart';
import 'router.dart';

var _busy = false;
DateTime? _lastCheck;

/// Looks for a newer version a few seconds after the app opens and, when it comes back to the front after a while, and offers it.
Future<void> promptForUpdate({Duration wait = const Duration(seconds: 4)}) async {
  if (!Platform.isAndroid || _busy) return;
  final last = _lastCheck;
  if (last != null && DateTime.now().difference(last) < const Duration(hours: 6)) return;
  _busy = true;
  try {
    await Future<void>.delayed(wait);
    final navigator = appRouter.routerDelegate.navigatorKey;
    // Not over the first-start tour.
    if (navigator.currentContext == null || appRouter.routerDelegate.currentConfiguration.uri.path == '/tour') return;
    _lastCheck = DateTime.now();
    await offerUpdate(navigator.currentContext!, source: PlayUpdateSource());
  } catch (_) {
    // An update prompt must never get in the way of the app.
  } finally {
    _busy = false;
  }
}

/// Checks again when the app returns to the front.
class UpdateWatcher with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(promptForUpdate(wait: const Duration(seconds: 1)));
  }
}
