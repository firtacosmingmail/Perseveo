import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_providers.dart';
import 'analytics_consent.dart';

/// What the prompt and the Settings switch say is collected.
const analyticsConsentExplanation =
    'Which screens and features you use, and crash reports, linked to a '
    'random account id. Never your email, your name or anything you type. '
    'Processed by PostHog in the EU. You can change this in Settings.';

/// The one-time analytics question (EEA/UK and unknown regions), shown
/// right after the ad consent form. Resolves to the answer; it cannot be
/// dismissed without one.
Future<bool?> showAnalyticsConsentDialog(BuildContext context) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const ValueKey('analytics-consent-dialog'),
          title: const Text('Help improve Perseveo?'),
          content: const Text(
            'Share anonymous usage analytics with us: '
            '$analyticsConsentExplanation',
          ),
          actions: [
            TextButton(
              key: const ValueKey('analytics-consent-deny'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No thanks'),
            ),
            FilledButton(
              key: const ValueKey('analytics-consent-allow'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Allow'),
            ),
          ],
        ),
      ),
    );

/// The Settings "Privacy" section: "Share anonymous usage analytics"
/// (PostHog opt-in / opt-out, remembered on this device). Hidden in builds
/// without a PostHog key.
class AnalyticsSettingsSection extends ConsumerWidget {
  const AnalyticsSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(analyticsAvailableProvider)) return const SizedBox.shrink();
    final enabled = ref.watch(analyticsConsentProvider).enabled;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Privacy', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: SwitchListTile(
              key: const ValueKey('settings-analytics'),
              secondary: const Text('📊', style: TextStyle(fontSize: 24)),
              title: const Text('Share anonymous usage analytics'),
              subtitle: const Text(analyticsConsentExplanation),
              value: enabled,
              onChanged: (v) =>
                  ref.read(analyticsConsentProvider.notifier).setAllowed(v),
            ),
          ),
        ],
      ),
    );
  }
}
