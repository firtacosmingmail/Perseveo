import 'package:flutter/material.dart';

import '../notification_entry.dart';
import 'notification_visuals.dart';

/// The single calm banner for the most recent missed notification that is
/// still relevant (docs/NOTIFICATIONS.md "Missed notifications"). Tapping
/// it (or "Open") does what tapping the notification does; "Not now" just
/// hides it (it stays in the notifications list).
MaterialBanner missedNotificationBanner({
  required BuildContext context,
  required NotificationEntry entry,
  required Color color,
  required VoidCallback onOpen,
  required VoidCallback onDismiss,
}) {
  final theme = Theme.of(context);
  return MaterialBanner(
    key: const ValueKey('missed-banner'),
    backgroundColor: theme.colorScheme.surfaceContainerHigh,
    leading: NotificationKindAvatar(kind: entry.kind, color: color),
    content: Semantics(
      button: true,
      label:
          'You missed: ${notificationKindLabel(entry.kind)}. ${entry.title}. '
          '${entry.body}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'While you were away',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              entry.title,
              style: theme.textTheme.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (entry.body.isNotEmpty)
              Text(
                entry.body,
                style: theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        key: const ValueKey('missed-banner-dismiss'),
        onPressed: onDismiss,
        child: const Text('Not now'),
      ),
      TextButton(
        key: const ValueKey('missed-banner-open'),
        onPressed: onOpen,
        child: const Text('Open'),
      ),
    ],
  );
}
