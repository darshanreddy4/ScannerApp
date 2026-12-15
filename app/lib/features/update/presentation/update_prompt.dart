import 'package:flutter/material.dart' hide Text;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/text.dart';
import '../../settings/presentation/app_links.dart';
import '../data/update_store.dart';
import '../domain/app_update.dart';

/// Tells the person a new version is out, with an Update button and a way to say Later. Asks nothing when the app is up to date or
/// when "Later" was chosen for this version a short while ago. Returns whether the dialog was shown.
Future<bool> offerUpdate(
  BuildContext context, {
  required UpdateSource source,
  UpdateStore store = const UpdateStore(),
  DateTime Function() now = DateTime.now,
  Future<void> Function()? openStore,
}) async {
  final update = await source.check();
  if (update == null || !context.mounted || !await store.shouldAsk(update.versionCode, now()) || !context.mounted) return false;
  final accept = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(AppIcons.download, color: AppColors.primary, size: 30),
      title: const Text('A new version of Doculoom is ready', textAlign: TextAlign.center),
      content: const Text(
        'Update now to get the latest fixes and features. Your documents stay as they are.',
        textAlign: TextAlign.center,
        style: TextStyle(height: 1.4),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(key: const ValueKey('update-later'), onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')),
        FilledButton(key: const ValueKey('update-now'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
      ],
    ),
  );
  if (accept != true) {
    await store.later(update.versionCode, now());
    return true;
  }
  if (await source.install(update)) return true;
  if (openStore != null) {
    await openStore();
  } else if (context.mounted) {
    await rateApp(context);
  }
  return true;
}
