import 'package:flutter/material.dart';

import '../../../projects/models/projects_data.dart';
import '../../../projects/ui/widgets/project_widgets.dart';
import '../notification_entry.dart';

/// The icon of a notification kind (list rows, the missed banner).
IconData notificationKindIcon(NotificationKind kind) => switch (kind) {
  NotificationKind.lead => Icons.schedule_rounded,
  NotificationKind.start => Icons.play_circle_outline_rounded,
  NotificationKind.phase => Icons.self_improvement_rounded,
  NotificationKind.blockDone => Icons.check_circle_outline_rounded,
  NotificationKind.deadline => Icons.flag_outlined,
  NotificationKind.planTask => Icons.task_alt_rounded,
  NotificationKind.habit => Icons.repeat_rounded,
  NotificationKind.test => Icons.notifications_active_outlined,
  NotificationKind.projectOther => Icons.folder_outlined,
};

/// A short name of the kind, for screen readers.
String notificationKindLabel(NotificationKind kind) => switch (kind) {
  NotificationKind.lead => 'Block reminder',
  NotificationKind.start => 'Block start',
  NotificationKind.phase => 'Focus timer',
  NotificationKind.blockDone => 'Block done',
  NotificationKind.deadline => 'Goal date',
  NotificationKind.planTask => 'Plan task',
  NotificationKind.habit => 'Habit reminder',
  NotificationKind.test => 'Test reminder',
  NotificationKind.projectOther => 'Project reminder',
};

/// The project colour of a Projects notification, else the theme's
/// primary colour.
Color notificationAccent(
  BuildContext context,
  NotificationEntry entry,
  ProjectsData? data,
) {
  final projectId = entry.projectId;
  if (projectId != null && data != null && data.project(projectId) != null) {
    return projectColorIn(data, projectId);
  }
  return Theme.of(context).colorScheme.primary;
}

/// The kind icon in a soft circle of [color].
class NotificationKindAvatar extends StatelessWidget {
  final NotificationKind kind;
  final Color color;
  final bool muted;

  const NotificationKindAvatar({
    super.key,
    required this.kind,
    required this.color,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = muted ? scheme.outline : color;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 20,
        backgroundColor: c.withValues(alpha: 0.15),
        child: Icon(notificationKindIcon(kind), color: c, size: 22),
      ),
    );
  }
}
