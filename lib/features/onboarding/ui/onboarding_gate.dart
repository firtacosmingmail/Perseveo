import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../onboarding_providers.dart';

/// Wraps the app shell (the tabs) on the first run
/// (FeatureFlags.onboarding, [onboardingGateProvider]):
/// - while the decision is pending (a new device's first pull is on its
///   way) it shows a neutral loading screen instead of an empty Today;
/// - when the wizard is needed it goes to `/welcome` without showing the
///   tabs first;
/// - otherwise it shows [child].
///
/// The loading screen never stays longer than [maxWait], and never comes
/// back once the tabs were shown: then the tabs stay (the wizard can still
/// open once the first sync lands).
class OnboardingGate extends ConsumerStatefulWidget {
  static const maxWait = Duration(seconds: 10);

  final Widget child;

  const OnboardingGate({super.key, required this.child});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  Timer? _wait;
  bool _waitedEnough = false;
  bool _released = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<OnboardingGateState>(onboardingGateProvider, (_, next) {
      switch (next) {
        case OnboardingGateState.pending:
          _wait ??= Timer(OnboardingGate.maxWait, () {
            if (mounted) setState(() => _waitedEnough = true);
          });
        case OnboardingGateState.wizard:
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                ref.read(onboardingGateProvider) ==
                    OnboardingGateState.wizard) {
              GoRouter.of(context).go(AppRoutes.welcome);
            }
          });
        case OnboardingGateState.app:
          break;
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(onboardingGateProvider);
    // Once the tabs are shown they stay (a later sync never hides them).
    if (gate == OnboardingGateState.app) _released = true;
    final hold = switch (gate) {
      OnboardingGateState.pending => !_waitedEnough && !_released,
      OnboardingGateState.wizard => true,
      OnboardingGateState.app => false,
    };
    return hold ? const _GettingReady() : widget.child;
  }
}

/// The neutral loading screen of [OnboardingGate].
class _GettingReady extends StatelessWidget {
  const _GettingReady();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      key: const ValueKey('onboarding-gate-loading'),
      body: Center(
        child: Semantics(
          liveRegion: true,
          label: 'Getting your account ready',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 16),
              ExcludeSemantics(
                child: Text(
                  'Getting your account ready…',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
