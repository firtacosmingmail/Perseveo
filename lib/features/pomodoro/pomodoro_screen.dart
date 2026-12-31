import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_routes.dart';
import '../../core/widgets/message_view.dart';
import '../../domain/providers.dart';
import 'pomodoro_service.dart';
import 'pomodoro_timer.dart';

/// The in-app view of the Pomodoro widget's timer (`/pomodoro`, opened by
/// tapping the widget body, `perseveo://pomodoro`). It reads the same
/// shared state as the widget (two timestamps, so both count down to the
/// same second) and offers Stop (Reset when done). It never starts a timer
/// and never creates a time-block focus session; a Pomodoro is not a block
/// and never counts as attended (docs/FOCUS.md "Pomodoro widget").
class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key});

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen>
    with WidgetsBindingObserver {
  PomodoroTimer? _timer;
  bool _loaded = false;
  bool _busy = false;
  Timer? _ticker;

  PomodoroService get _service => ref.read(pomodoroServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  /// The widget may have started or stopped it while the app was away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    final timer = await _service.read();
    if (!mounted) return;
    setState(() {
      _timer = timer;
      _loaded = true;
    });
    _tick();
  }

  void _tick() {
    if (!mounted) return;
    final timer = _timer;
    if (timer != null &&
        !timer.finishedRecorded &&
        timer.statusAt(ref.read(clockProvider)()) == PomodoroStatus.done) {
      _timer = timer.copyWith(finishedRecorded: true);
      unawaited(_service.markFinished(timer));
    }
    setState(() {});
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    await _service.stop();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _timer = null;
    });
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.today);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(clockProvider)();
    final timer = _timer;
    final status = timer?.statusAt(now) ?? PomodoroStatus.idle;
    final theme = Theme.of(context);

    final Widget body;
    if (!_loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (timer == null || status == PomodoroStatus.idle) {
      body = const MessageView(
        key: ValueKey('pomodoro-idle'),
        emoji: '🍅',
        title: 'No Pomodoro running',
        message:
            'Start one from the Pomodoro widget on your home screen. '
            'It counts down there and here.',
      );
    } else {
      final done = status == PomodoroStatus.done;
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                done ? 'Done' : 'Pomodoro · ${timer.minutes} min',
                key: const ValueKey('pomodoro-state'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(
                formatPomodoro(timer.remainingAt(now)),
                key: const ValueKey('pomodoro-countdown'),
                style: theme.textTheme.displayLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                done
                    ? 'Nice work. Take a short break.'
                    : 'A Pomodoro is not a time block: it never counts as '
                          'attended.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                key: const ValueKey('pomodoro-stop'),
                onPressed: _busy ? null : _stop,
                icon: Icon(done ? Icons.replay_rounded : Icons.stop_rounded),
                label: Text(done ? 'Reset' : 'Stop'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pomodoro'),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: _leave,
        ),
      ),
      body: SafeArea(child: body),
    );
  }
}
