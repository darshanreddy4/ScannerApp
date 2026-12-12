import 'package:shared_preferences/shared_preferences.dart';

/// Remembers that the short tour was shown, so it opens once by itself.
class TourStore {
  static const _key = 'tour_seen_v1';

  /// True when the tour was shown before (or when this cannot be read, so it never shows over and over).
  static Future<bool> seen() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markSeen() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, true);
    } catch (_) {
      // The tour may show once more.
    }
  }
}
