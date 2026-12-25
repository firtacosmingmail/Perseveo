import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/providers.dart';
import '../../features/notifications/inbox/notification_entry.dart';
import '../../features/notifications/inbox/notification_inbox_providers.dart';
import '../../features/notifications/inbox/ui/missed_notification_banner.dart';
import '../../features/notifications/inbox/ui/notification_visuals.dart';
import '../../features/notifications/notifications_providers.dart';
import '../../features/projects/projects_providers.dart';
import '../../features/projects/ui/bad_day_sheets.dart';
import '../../features/projects/ui/missed_block_sheet.dart';

/// Bottom-navigation shell for the Today / Week / Projects tabs.
///
/// App-wide overlays can be added around the [navigationShell] here.
class AppShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Roll "today" over when the app comes back after midnight, and offer
    // the missed-block sheet on each open and each return to the
    // foreground (FeatureFlags.missedBlock).
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(todayProvider);
        _offerMissedBlocks();
      },
    );
    _banner = ref.read(notificationInboxProvider).pendingBanner
      ..addListener(_onBannerChanged);
    _offerMissedBlocks();
  }

  ValueNotifier<NotificationEntry?>? _banner;
  GoRouter? _router;

  /// Set while missed sessions wait for the tabs to be on top again (the
  /// app came back on /focus or a wizard pushed over the tabs).
  bool _offerWhenOnTop = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router?..routerDelegate.addListener(_onRouteChanged);
    }
  }

  void _onRouteChanged() {
    if (_offerWhenOnTop) _offerMissedBlocks();
  }

  /// Set while the missed-block / bad-day sheets are being offered: the
  /// missed-notification banner waits for them, so the user never gets
  /// two things at once.
  bool _offering = false;

  /// After the current frame, so the route stack has settled (a resume
  /// can come with a notification tap that opens /focus).
  void _offerMissedBlocks() {
    if (!mounted) return;
    _offering = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        final done = await offerMissedBlocks(context, ref);
        _offerWhenOnTop = !done;
        // Then at most one bad-day prompt (a lighter plan, the two-week
        // check-in or a fresh start; docs/PROJECTS.md "Bad-day kit").
        if (done && mounted) await offerBadDayKit(context, ref);
      } finally {
        _offering = false;
        _showMissedBanner();
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// The one missed notification still relevant (NotificationInbox), as a
  /// calm banner, once nothing else is being offered.
  void _showMissedBanner() {
    if (!mounted || _offering) return;
    final inbox = ref.read(notificationInboxProvider);
    if (inbox.pendingBanner.value == null) return;
    final entry = inbox.takeBanner();
    if (entry == null) return;
    // Time passed while the sheets were open.
    if (!ref.read(notificationRelevanceProvider)(entry)) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..clearMaterialBanners()
      ..showMaterialBanner(
        missedNotificationBanner(
          context: context,
          entry: entry,
          color: notificationAccent(
            context,
            entry,
            ref.read(projectRepositoryProvider).getData(),
          ),
          onOpen: () {
            messenger.hideCurrentMaterialBanner();
            // Exactly like tapping the notification: the same routing and
            // reminder_opened (action tap); listed as read.
            ref.read(notificationTapsProvider).add(entry.toTap());
          },
          onDismiss: () {
            messenger.hideCurrentMaterialBanner();
            inbox.markRead(entry);
          },
        ),
      );
  }

  void _onBannerChanged() {
    if (ref.read(notificationInboxProvider).pendingBanner.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showMissedBanner());
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  @override
  void dispose() {
    _banner?.removeListener(_onBannerChanged);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  void _onTap(int index) => widget.navigationShell.goBranch(
    index,
    initialLocation: index == widget.navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.navigationShell.currentIndex,
        onDestinationSelected: _onTap,
        destinations: const [
          NavigationDestination(
            key: ValueKey('tab-today'),
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            key: ValueKey('tab-week'),
            icon: Icon(Icons.view_week_outlined),
            selectedIcon: Icon(Icons.view_week_rounded),
            label: 'Week',
          ),
          NavigationDestination(
            key: ValueKey('tab-goals'),
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: 'Projects',
          ),
        ],
      ),
    );
  }
}
