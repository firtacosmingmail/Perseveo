import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/links/external_links.dart';
import '../../../core/router/app_routes.dart';
import '../plus_constants.dart';
import '../plus_status.dart';

/// Settings › "Perseveo Plus" (buy any time, docs/PLUS.md): opens the Plus
/// screen; when subscribed it says so and adds "Manage subscription", which
/// opens the store's subscription page. Shown with `FeatureFlags.paywall`,
/// and always for an account that has Plus.
class PlusSettingsSection extends ConsumerWidget {
  const PlusSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plus = ref.watch(plusControllerProvider);
    final flag = ref.watch(featureFlagsProvider).paywall;
    if (!flag && !plus.isPlus) return const SizedBox.shrink();
    final theme = Theme.of(context);
    Future<void> manage() async {
      final url =
          plus.customer.managementUrl ??
          (defaultTargetPlatform == TargetPlatform.iOS
              ? PlusLinks.appStoreSubscriptions
              : PlusLinks.playSubscriptions);
      await ref.read(externalLinkOpenerProvider)(Uri.parse(url));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Perseveo Plus', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  key: const ValueKey('settings-plus'),
                  leading: Icon(
                    Icons.workspace_premium_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('Perseveo Plus'),
                  subtitle: Text(
                    plus.isPlus
                        ? (plus.customer.inTrial
                              ? 'Free trial active'
                              : 'Active. Thank you!')
                        : 'Unlimited projects, no ads, every widget',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(
                    AppRoutes.plusFrom(AppRoutes.plusFromSettings),
                  ),
                ),
                if (plus.isPlus)
                  ListTile(
                    key: const ValueKey('settings-plus-manage'),
                    leading: const Icon(Icons.manage_accounts_rounded),
                    title: const Text('Manage subscription'),
                    subtitle: Text(
                      defaultTargetPlatform == TargetPlatform.iOS
                          ? 'Change or cancel in the App Store'
                          : 'Change or cancel in Google Play',
                    ),
                    trailing: const Icon(Icons.open_in_new_rounded),
                    onTap: manage,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
