import 'dart:io';

import 'package:in_app_update/in_app_update.dart';

import '../domain/app_update.dart';

/// Asks Google Play whether a newer version is out, and lets Play download and install it.
class PlayUpdateSource implements UpdateSource {
  @override
  Future<AvailableUpdate?> check() async {
    if (!Platform.isAndroid) return null;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return null;
      return AvailableUpdate(
        versionCode: info.availableVersionCode ?? 0,
        immediateAllowed: info.immediateUpdateAllowed,
        flexibleAllowed: info.flexibleUpdateAllowed,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> install(AvailableUpdate update) async {
    try {
      if (update.immediateAllowed) {
        return await InAppUpdate.performImmediateUpdate() != AppUpdateResult.inAppUpdateFailed;
      }
      if (update.flexibleAllowed) {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) await InAppUpdate.completeFlexibleUpdate();
        return result != AppUpdateResult.inAppUpdateFailed;
      }
    } catch (_) {
      // The store page is opened instead.
    }
    return false;
  }
}
