import 'package:shared_preferences/shared_preferences.dart';

/// Remembers a "Later" so the same version is not asked about again right away.
class UpdateStore {
  const UpdateStore({this.quiet = const Duration(days: 3)});

  static const _versionKey = 'update_later_version';
  static const _atKey = 'update_later_at';

  /// How long a version is left alone after "Later".
  final Duration quiet;

  Future<bool> shouldAsk(int versionCode, DateTime now) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getInt(_versionKey) != versionCode) return true;
      final at = prefs.getInt(_atKey);
      return at == null || now.difference(DateTime.fromMillisecondsSinceEpoch(at)) >= quiet;
    } catch (_) {
      return true;
    }
  }

  Future<void> later(int versionCode, DateTime now) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_versionKey, versionCode);
      await prefs.setInt(_atKey, now.millisecondsSinceEpoch);
    } catch (_) {
      // It may ask again at the next start.
    }
  }
}
