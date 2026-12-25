import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/analytics/analytics_events.dart';
import '../../../../core/analytics/analytics_providers.dart';
import '../../../../core/config/feature_flags.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/utils/dates.dart';
import '../../../../domain/providers.dart';
import '../../../focus/domain/focus_rules.dart' show formatClock;
import '../../../projects/models/projects_data.dart';
import '../../../projects/projects_providers.dart';
import '../../../projects/ui/widgets/project_widgets.dart' show shortDate;
import '../../notification_taps.dart';
import '../notification_entry.dart';
import '../notification_inbox_providers.dart';
import 'notification_visuals.dart';

/// `/notifications`: the recent notifications, delivered and missed, newest
/// first, grouped by day (docs/NOTIFICATIONS.md "Notifications list").
///
/// * Opening it marks everything read (rows unread at open keep a small
///   "New" dot while the screen is open).
/// * A row whose reason is still active ([isNotificationRelevant]) does
///   what the notification does when tapped; a stale one is shown muted
///   with "No longer active" and is informational only.
/// * "Clear all" empties the list.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Set<String> _newAtOpen = const {};

  @override
  void initState() {
    super.initState();
    final entries = ref.read(notificationEntriesProvider);
    _newAtOpen = {
      for (final e in entries)
        if (!e.read) e.key,
    };
    ref
        .read(analyticsProvider)
        .notificationsListOpened(
          unread: _newAtOpen.length,
          total: entries.length,
        );
    ref.read(notificationInboxProvider).markAllRead();
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all notifications?'),
        content: const Text('The list will be empty. Reminders still arrive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('notifications-clear-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (ok ?? false) await ref.read(notificationInboxProvider).clear();
  }

  void _open(NotificationEntry e) {
    final location = notificationTapLocation(
      e.toTap(),
      focusTimer: ref.read(featureFlagsProvider).focusTimer,
    );
    context.go(location ?? AppRoutes.today);
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(notificationEntriesProvider);
    final data = ref.watch(projectsDataProvider).value;
    final relevant = ref.watch(notificationRelevanceProvider);
    final today = dateOnly(ref.watch(clockProvider)());

    final children = <Widget>[];
    DateTime? day;
    for (final e in entries) {
      final d = dateOnly(e.firedAt);
      if (d != day) {
        day = d;
        children.add(_DayHeader(label: _dayLabel(d, today)));
      }
      final active = relevant(e);
      children.add(
        _NotificationTile(
          entry: e,
          data: data,
          active: active,
          isNew: _newAtOpen.contains(e.key),
          onTap: active ? () => _open(e) : null,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (entries.isNotEmpty)
            TextButton(
              key: const ValueKey('notifications-clear'),
              onPressed: _clearAll,
              child: const Text('Clear all'),
            ),
        ],
      ),
      body: entries.isEmpty
          ? const _EmptyView()
          : ListView(
              key: const ValueKey('notifications-list'),
              padding: const EdgeInsets.only(bottom: 24),
              children: children,
            ),
    );
  }
}

String _dayLabel(DateTime day, DateTime today) {
  if (day == today) return 'Today';
  if (day == addDays(today, -1)) return 'Yesterday';
  return shortDate(day);
}

class _DayHeader extends StatelessWidget {
  final String label;

  const _DayHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
        child: Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationEntry entry;
  final ProjectsData? data;
  final bool active;
  final bool isNew;
  final VoidCallback? onTap;

  const _NotificationTile({
    required this.entry,
    required this.data,
    required this.active,
    required this.isNew,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = formatClock(entry.firedAt);
    final muted = !active;
    final textColor = muted ? scheme.onSurfaceVariant : scheme.onSurface;
    final label = [
      if (isNew) 'New.',
      '${notificationKindLabel(entry.kind)}, $time.',
      entry.title,
      if (entry.body.isNotEmpty) entry.body,
      if (muted) 'No longer active.',
    ].join(' ');
    return Semantics(
      key: ValueKey('notification-${entry.key}'),
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NotificationKindAvatar(
                kind: entry.kind,
                color: notificationAccent(context, entry, data),
                muted: muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (isNew) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: const ValueKey('notification-new-dot'),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (entry.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        entry.body,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: textColor,
                        ),
                      ),
                    ],
                    if (muted) ...[
                      const SizedBox(height: 4),
                      Text(
                        'No longer active',
                        key: const ValueKey('notification-stale'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.outline,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      key: const ValueKey('notifications-empty'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('Nothing here yet', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Reminders you get or miss will show up here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bell in the Today header: opens [NotificationsScreen]; a dot when
/// something is unread.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider);
    final label = unread == 0
        ? 'Notifications'
        : 'Notifications, $unread unread';
    return IconButton(
      key: const ValueKey('notifications-bell'),
      tooltip: 'Notifications',
      onPressed: () => context.push(AppRoutes.notifications),
      icon: Semantics(
        label: label,
        excludeSemantics: true,
        child: Badge(
          key: const ValueKey('notifications-unread-dot'),
          isLabelVisible: unread > 0,
          smallSize: 9,
          child: Icon(
            unread > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
          ),
        ),
      ),
    );
  }
}
