import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plus_status.dart';

/// Keeps [plusControllerProvider] alive for the whole app run, so
/// RevenueCat follows sign-in / sign-out and its customer-info listener
/// stays registered even while no screen reads the plan. Listens instead
/// of watching, so a plan change does not rebuild the app.
class PlusBootstrap extends ConsumerWidget {
  final Widget child;

  const PlusBootstrap({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(plusControllerProvider, (_, _) {});
    return child;
  }
}
