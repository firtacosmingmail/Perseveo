import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'feature_flags_controller.dart';

/// Keeps [featureFlagsControllerProvider] alive for the whole app run (it
/// follows the signed-in account and fetches at start and on user changes)
/// and forwards app resumes to it ([FeatureFlagsController.onResume],
/// throttled). Listens instead of watching, so a flag change does not
/// rebuild the whole app; the readers of `featureFlagsProvider` rebuild.
/// Wraps the app in `main.dart`, like `PlusBootstrap`.
class FeatureFlagsBootstrap extends ConsumerStatefulWidget {
  final Widget child;

  const FeatureFlagsBootstrap({super.key, required this.child});

  @override
  ConsumerState<FeatureFlagsBootstrap> createState() =>
      _FeatureFlagsBootstrapState();
}

class _FeatureFlagsBootstrapState extends ConsumerState<FeatureFlagsBootstrap> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    ref.listenManual(featureFlagsControllerProvider, (_, _) {});
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          ref.read(featureFlagsControllerProvider.notifier).onResume(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
