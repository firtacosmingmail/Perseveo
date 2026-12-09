import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../focus_providers.dart';
import '../silence/focus_dnd.dart';

/// "Silence my phone during focus" in Settings › Focus timer (docs/FOCUS.md
/// "Silence my phone"). Hidden on the web.
///
/// * Android: turning it on without the Do Not Disturb access explains why
///   in one short dialog, then opens the system access list; a warning row
///   stays while the access is missing.
/// * iOS: apps cannot change Focus, so turning it on shows the "Set up with
///   Shortcuts" guide (and a row to reopen it).
class FocusSilenceTiles extends ConsumerWidget {
  const FocusSilenceTiles({super.key});

  Future<void> _onChanged(
    BuildContext context,
    WidgetRef ref,
    FocusSilencePlatform platform,
    bool value,
  ) async {
    final notifier = ref.read(focusSilenceProvider.notifier);
    if (!value) return notifier.set(false);
    switch (platform) {
      case FocusSilencePlatform.android:
        final dnd = ref.read(focusDndProvider);
        if (await dnd.hasAccess() == true) return notifier.set(true);
        if (!context.mounted) return;
        final open = await showDialog<bool>(
          context: context,
          builder: (_) => const _AccessDialog(),
        );
        if (open != true) return;
        await notifier.set(true);
        await dnd.openAccessSettings();
        ref.invalidate(focusDndAccessProvider);
      case FocusSilencePlatform.ios:
        await notifier.set(true);
        if (context.mounted) await showShortcutsGuide(context);
      case FocusSilencePlatform.unsupported:
        return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(focusSilencePlatformProvider);
    if (platform == FocusSilencePlatform.unsupported) {
      return const SizedBox.shrink();
    }
    final on = ref.watch(focusSilenceProvider);
    final theme = Theme.of(context);
    final android = platform == FocusSilencePlatform.android;
    final accessMissing =
        android && on && ref.watch(focusDndAccessProvider).value == false;

    Future<void> allow() async {
      await ref.read(focusDndProvider).openAccessSettings();
      ref.invalidate(focusDndAccessProvider);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          key: const ValueKey('settings-focus-silence'),
          secondary: const Text('🔕', style: TextStyle(fontSize: 24)),
          title: const Text('Silence my phone during focus'),
          subtitle: Text(
            android
                ? 'Do Not Disturb while a block runs. Perseveo’s focus '
                      'alerts still come through.'
                : 'With a Shortcuts automation. iPhone doesn’t let apps '
                      'silence the phone themselves.',
          ),
          value: on,
          onChanged: (v) => _onChanged(context, ref, platform, v),
        ),
        if (accessMissing)
          ListTile(
            key: const ValueKey('settings-focus-silence-warning'),
            leading: Icon(
              Icons.do_not_disturb_off_rounded,
              color: theme.colorScheme.error,
            ),
            title: const Text('Perseveo can’t silence your phone yet'),
            subtitle: const Text('Allow Do Not Disturb access.'),
            trailing: TextButton(
              key: const ValueKey('settings-focus-silence-allow'),
              onPressed: allow,
              child: const Text('Allow'),
            ),
            onTap: allow,
          ),
        if (!android && on)
          ListTile(
            key: const ValueKey('settings-focus-silence-guide'),
            leading: const Icon(Icons.auto_awesome_rounded),
            title: const Text('Set up with Shortcuts'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showShortcutsGuide(context),
          ),
      ],
    );
  }
}

class _AccessDialog extends StatelessWidget {
  const _AccessDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const ValueKey('focus-silence-access-dialog'),
    title: const Text('Allow Do Not Disturb'),
    content: const Text(
      'To silence your phone while a block runs, Perseveo needs Do Not '
      'Disturb access. It turns it off again when the block ends or you '
      'pause.\n\nOn the next screen, find Perseveo and allow it.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Not now'),
      ),
      FilledButton(
        key: const ValueKey('focus-silence-open-settings'),
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('Open settings'),
      ),
    ],
  );
}

/// The iOS "Set up with Shortcuts" guide (a bottom sheet).
Future<void> showShortcutsGuide(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ShortcutsGuide(),
    );

/// How to let Shortcuts turn Do Not Disturb on and off with Perseveo's
/// "Start focus" and "End focus" (iOS). Honest about the limit: the app
/// cannot silence an iPhone by itself.
class ShortcutsGuide extends ConsumerWidget {
  const ShortcutsGuide({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    Widget step(String n, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              n,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );

    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('focus-shortcuts-guide'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Set up with Shortcuts', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'iPhone doesn’t let apps silence the phone, so Perseveo can’t '
              'do it by itself. Shortcuts can, once you set it up.',
              style: muted,
            ),
            const SizedBox(height: 16),
            Text('Start', style: theme.textTheme.titleSmall),
            step('1', 'In Shortcuts, tap + to make a new shortcut.'),
            step('2', 'Add Perseveo’s “Start focus”.'),
            step('3', 'Add “Set Focus”: Do Not Disturb, turn On.'),
            const SizedBox(height: 16),
            Text('End', style: theme.textTheme.titleSmall),
            step('1', 'Make another one with Perseveo’s “End focus”.'),
            step('2', 'Add “Set Focus”: Do Not Disturb, turn Off.'),
            const SizedBox(height: 16),
            Text(
              'Run them from Siri, the Home Screen or the Action button. Or, '
              'in the Automation tab: “When Perseveo is opened → Set Focus: '
              'Do Not Disturb On”, and “When Perseveo is closed → Off”.',
              style: muted,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('focus-shortcuts-open'),
                onPressed: () => ref.read(focusDndProvider).openShortcuts(),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open Shortcuts'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
