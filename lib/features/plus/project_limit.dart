/// The free plan's one-project limit (docs/PLUS.md "The free limit").
///
/// A free account may have ONE active (not archived) project. With one
/// active project it can't create another (New project button, the guided
/// setup from "New project") or unarchive one: it sees the Plus offer
/// instead ([ensureCanAddActiveProject]).
///
/// Nothing is ever deleted or hidden: an account that already has several
/// active projects (made before the limit, or while on Plus) keeps them
/// all, viewable and editable, archivable; it just can't add more until it
/// is back under the limit or on Plus.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_routes.dart';
import '../entitlements/entitlements.dart';
import '../projects/projects_providers.dart';

/// How many projects are active right now (`null` while not loaded).
int? activeProjectCount(WidgetRef ref) => ref
    .read(projectsDataProvider)
    .value
    ?.projects
    .where((p) => !p.archived)
    .length;

/// Whether one more project may become active now. While the projects are
/// not loaded yet it allows it (never block on a guess).
bool canAddActiveProject(WidgetRef ref) {
  final count = activeProjectCount(ref);
  if (count == null) return true;
  return ref.read(entitlementsProvider).canAddActiveProject(count);
}

/// Returns true when one more active project is allowed. Otherwise shows
/// the Plus offer sheet ([PlusLimitSheet]) and returns false.
Future<bool> ensureCanAddActiveProject(
  BuildContext context,
  WidgetRef ref,
) async {
  if (canAddActiveProject(ref)) return true;
  final seePlus = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const PlusLimitSheet(),
  );
  if (seePlus == true && context.mounted) {
    await context.push(AppRoutes.plusFrom(AppRoutes.plusFromProjectLimit));
  }
  return false;
}

/// "Your free plan has one active project": a calm explanation with "See
/// Perseveo Plus" (pops `true`) and "Not now".
class PlusLimitSheet extends StatelessWidget {
  const PlusLimitSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('plus-limit-sheet'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'One project at a time on the free plan',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Archive your current project to start a new one, or get '
              'Perseveo Plus for unlimited projects, no ads and every '
              'home-screen widget. Your projects stay as they are either way.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('plus-limit-see-plus'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('See Perseveo Plus'),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('plus-limit-not-now'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
