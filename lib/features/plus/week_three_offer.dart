/// The week-three offer (docs/PLUS.md): once a free account has kept time
/// blocks in three different weeks, the Today tab offers Plus ONCE, in a
/// calm sheet.
///
/// "Kept" reuses the attended marks of the projects data (a focus session
/// that met the attended rule, or "attended" set by hand), which are synced,
/// so the trigger is the same on every device. Whether the offer was shown
/// is stored on this device, per account ([WeekThreeOfferStore]): syncing it
/// would need a new kind in the server's `plan_prompts` check (a backend
/// change), and showing a one-time offer at most once per device is
/// harmless.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_routes.dart';
import '../../core/utils/dates.dart';
import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';
import '../auth/auth_providers.dart';
import '../entitlements/entitlements.dart';
import 'plus_status.dart';
import '../projects/models/projects_data.dart';
import '../projects/projects_providers.dart';

/// How many different weeks need a kept block.
const weekThreeKeptWeeks = 3;

/// The Monday of [d]'s week (local, date only; DST-safe).
DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// How many different weeks (Monday to Sunday) have at least one kept
/// (attended) block on or before [today].
int keptBlockWeeks(ProjectsData data, DateTime today) {
  final day = dateOnly(today);
  final weeks = <DateTime>{};
  for (final mark in data.sessionMarks.values) {
    if (!mark.isAttended) continue;
    final d = dateOnly(mark.date);
    if (d.isAfter(day)) continue;
    weeks.add(mondayOf(d));
  }
  return weeks.length;
}

/// Whether the offer is due: Plus can be bought in this build, the account
/// is on the free plan, it was not shown yet, and blocks were kept in
/// [weekThreeKeptWeeks] different weeks.
bool weekThreeOfferDue({
  required bool plusOffered,
  required Plan plan,
  required bool alreadyShown,
  required int keptWeeks,
}) =>
    plusOffered &&
    plan == Plan.free &&
    !alreadyShown &&
    keptWeeks >= weekThreeKeptWeeks;

/// Remembers, per account, that the week-three offer was shown (this
/// device only, see the library doc).
class WeekThreeOfferStore {
  static const boxName = 'plus_offer';

  final StringStore _store;

  WeekThreeOfferStore(this._store);

  bool wasShown(String userId) => _store.get(userId) != null;

  Future<void> markShown(String userId, DateTime at) =>
      _store.put(userId, at.toUtc().toIso8601String());
}

/// The device's week-three offer memory. `main.dart` overrides it with a
/// hive-backed store; the default keeps it in memory (tests).
final weekThreeOfferStoreProvider = Provider<WeekThreeOfferStore>(
  (ref) => WeekThreeOfferStore(MemoryStringStore()),
);

/// Wraps the Today tab: when [weekThreeOfferDue], shows [WeekThreeOfferSheet]
/// once (marked shown as it opens) on top of the current screen, but never
/// over another sheet or dialog.
class WeekThreeOfferHost extends ConsumerStatefulWidget {
  final Widget child;

  const WeekThreeOfferHost({super.key, required this.child});

  @override
  ConsumerState<WeekThreeOfferHost> createState() => _WeekThreeOfferHostState();
}

class _WeekThreeOfferHostState extends ConsumerState<WeekThreeOfferHost> {
  bool _showing = false;

  void _check() {
    if (_showing || !mounted) return;
    // Cheap checks first: nothing else is read while Plus is not offered.
    if (!ref.read(plusOfferedProvider)) return;
    if (ref.read(entitlementsProvider).plan != Plan.free) return;
    // Only once RevenueCat answered: never offer Plus to a subscriber whose
    // plan is not known yet (first start, offline).
    if (ref.read(plusControllerProvider).source != PlusSource.live) return;
    final auth = ref.read(authControllerProvider);
    if (auth is! SignedIn) return;
    final userId = auth.session.user.id;
    final data = ref.read(projectsDataProvider).value;
    if (data == null) return;
    final store = ref.read(weekThreeOfferStoreProvider);
    final now = ref.read(clockProvider)();
    final due = weekThreeOfferDue(
      plusOffered: ref.read(plusOfferedProvider),
      plan: ref.read(entitlementsProvider).plan,
      alreadyShown: store.wasShown(userId),
      keptWeeks: keptBlockWeeks(data, now),
    );
    if (!due) return;
    // Only when this screen is on top (no sheet, dialog or pushed route).
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _showing = true;
    store.markShown(userId, now);
    showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const WeekThreeOfferSheet(),
    ).then((seePlus) {
      if (seePlus == true && mounted) {
        context.push(AppRoutes.plusFrom(AppRoutes.plusFromWeekThree));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Re-check when the data or the plan changes (e.g. a block marked kept).
    ref.watch(projectsDataProvider);
    ref.watch(entitlementsProvider);
    if (ref.watch(plusOfferedProvider)) ref.watch(plusControllerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    return widget.child;
  }
}

/// "Three weeks of kept blocks": congratulates, says what Plus adds, "See
/// Perseveo Plus" (pops `true`) and "Not now".
class WeekThreeOfferSheet extends StatelessWidget {
  const WeekThreeOfferSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('week-three-offer'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Three weeks of kept blocks',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'You\'ve kept your time blocks across three weeks now. Nicely '
              'done. If Perseveo helps, Plus adds unlimited projects, no '
              'ads and every home-screen widget, including the Pomodoro '
              'widget, with a free trial first.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('week-three-see-plus'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('See Perseveo Plus'),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('week-three-not-now'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
