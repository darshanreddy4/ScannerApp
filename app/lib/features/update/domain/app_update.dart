/// A newer version of the app that is ready to install.
class AvailableUpdate {
  const AvailableUpdate({required this.versionCode, this.immediateAllowed = false, this.flexibleAllowed = false});
  final int versionCode;
  final bool immediateAllowed;
  final bool flexibleAllowed;
}

/// Where news of a new version comes from, and how it is installed.
abstract class UpdateSource {
  /// The update that is waiting, or null when the app is up to date or the store cannot be asked (an app that is not from Google Play).
  Future<AvailableUpdate?> check();

  /// Starts the update. False when it could not be started, so the store page can be opened instead.
  Future<bool> install(AvailableUpdate update);
}
