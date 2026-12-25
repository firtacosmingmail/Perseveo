import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/analytics/analytics_events.dart';
import '../reminder_check_providers.dart';
import 'reminder_fix_guide.dart';

enum _Stage { idle, sent, passed, failed, skipped }

/// The reminder test (setup wizard and Settings): sends a test reminder
/// and asks whether it arrived: "I got it", "It didn't arrive" (the fix
/// guide, then "Send another test") or "Skip this check". Each answer is
/// recorded (`reminder_test_*`, docs/ANALYTICS.md).
///
/// [onResolved] fires on "I got it" and "Skip this check": the wizard
/// cannot finish before one of them.
class ReminderTestCard extends ConsumerStatefulWidget {
  final ReminderTestSource source;

  /// Send the test as soon as the card appears (the wizard does, right
  /// after the permission answer).
  final bool sendOnStart;

  /// Show the fix guide inside the card after "It didn't arrive" (off on
  /// the check screen, which always shows it below).
  final bool embedGuide;
  final ValueChanged<ReminderTestResult>? onResolved;

  const ReminderTestCard({
    super.key,
    required this.source,
    this.sendOnStart = false,
    this.embedGuide = true,
    this.onResolved,
  });

  @override
  ConsumerState<ReminderTestCard> createState() => _ReminderTestCardState();
}

class _ReminderTestCardState extends ConsumerState<ReminderTestCard> {
  _Stage _stage = _Stage.idle;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.sendOnStart) _send();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    await ref.read(reminderCheckProvider.notifier).sendTest();
    if (!mounted) return;
    setState(() {
      _sending = false;
      _stage = _Stage.sent;
    });
  }

  Future<void> _answer(ReminderTestResult result) async {
    setState(
      () => _stage = switch (result) {
        ReminderTestResult.passed => _Stage.passed,
        ReminderTestResult.failed => _Stage.failed,
        ReminderTestResult.skipped => _Stage.skipped,
      },
    );
    await ref
        .read(reminderCheckProvider.notifier)
        .recordTest(result, widget.source);
    if (result != ReminderTestResult.failed) widget.onResolved?.call(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final skip = TextButton(
      key: const ValueKey('reminder-test-skip'),
      onPressed: () => _answer(ReminderTestResult.skipped),
      child: const Text('Skip this check'),
    );
    final again = FilledButton.tonalIcon(
      key: const ValueKey('reminder-test-again'),
      onPressed: _sending ? null : _send,
      icon: const Icon(Icons.refresh_rounded),
      label: const Text('Send another test'),
    );
    final children = switch (_stage) {
      _Stage.idle => [
        Text(
          'Send yourself a test reminder to make sure they reach you.',
          style: muted,
        ),
        _Buttons([
          FilledButton.icon(
            key: const ValueKey('reminder-test-send'),
            onPressed: _sending ? null : _send,
            icon: const Icon(Icons.send_rounded),
            label: const Text('Send a test reminder'),
          ),
          if (widget.source == ReminderTestSource.setup) skip,
        ]),
      ],
      _Stage.sent => [
        Text(
          'A test reminder is on its way and arrives in a few seconds. You '
          'can lock your phone and wait for it.',
          key: const ValueKey('reminder-test-sent'),
          style: muted,
        ),
        const SizedBox(height: 8),
        Text('Did it arrive?', style: theme.textTheme.titleSmall),
        _Buttons([
          FilledButton.icon(
            key: const ValueKey('reminder-test-got-it'),
            onPressed: () => _answer(ReminderTestResult.passed),
            icon: const Icon(Icons.check_rounded),
            label: const Text('I got it'),
          ),
          OutlinedButton(
            key: const ValueKey('reminder-test-failed'),
            onPressed: () => _answer(ReminderTestResult.failed),
            child: const Text("It didn't arrive"),
          ),
          skip,
        ]),
      ],
      _Stage.passed => [
        Row(
          key: const ValueKey('reminder-test-passed'),
          children: [
            Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            const Expanded(child: Text('Reminders reach you on this phone.')),
          ],
        ),
        if (widget.source == ReminderTestSource.settings)
          _Buttons([
            TextButton(
              key: const ValueKey('reminder-test-again'),
              onPressed: _sending ? null : _send,
              child: const Text('Send another test'),
            ),
          ]),
      ],
      _Stage.failed => [
        Text(
          "Let's find what is holding it back. Check these, then send "
          'another test.',
          key: const ValueKey('reminder-test-fix'),
          style: muted,
        ),
        if (widget.embedGuide) const ReminderFixGuide(),
        _Buttons([again, skip]),
      ],
      _Stage.skipped => [
        Text(
          'Check skipped. You can test reminders any time in Settings.',
          key: const ValueKey('reminder-test-skipped'),
          style: muted,
        ),
      ],
    };
    return Column(
      key: const ValueKey('reminder-test'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _Buttons extends StatelessWidget {
  final List<Widget> children;

  const _Buttons(this.children);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    ),
  );
}
