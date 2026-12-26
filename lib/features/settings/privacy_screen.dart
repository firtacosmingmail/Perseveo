import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/analytics/analytics_providers.dart';
import '../../core/links/external_links.dart';
import '../../core/router/app_routes.dart';
import '../ads/ad_privacy_settings.dart';
import '../ads/ad_service.dart';
import '../analytics/analytics_consent_ui.dart';
import '../plus/purchases_service.dart';

/// The Settings "Privacy" section: a row to the Privacy screen, the
/// analytics switch (builds with a PostHog key) and, when Google UMP asks
/// for one, "Ad privacy choices" (plus the debug-only consent reset).
class PrivacySettingsSection extends StatelessWidget {
  const PrivacySettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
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
            child: Column(
              children: [
                ListTile(
                  key: const ValueKey('settings-privacy'),
                  leading: const Text('🔒', style: TextStyle(fontSize: 24)),
                  title: const Text('Your privacy'),
                  subtitle: const Text('Calendar, ads and analytics'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.privacy),
                ),
                const AnalyticsSwitchTile(),
                const AdPrivacyTiles(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Settings › Privacy › Your privacy: what happens to calendar data, what
/// the ads may collect and how to turn ad tracking off, the analytics
/// switch, and links to the full policy and the web account deletion page.
/// Plain words; the full text is the website policy (docs/store/).
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final adService = ref.watch(adServiceProvider);
    final adChoices =
        ref.watch(adPrivacyOptionsRequiredProvider).value ?? false;
    final analyticsAvailable = ref.watch(analyticsAvailableProvider);
    final purchasesAvailable = ref.watch(purchasesServiceProvider).isAvailable;

    Widget heading(String key, String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        text,
        key: ValueKey(key),
        style: theme.textTheme.titleLarge,
      ),
    );
    Widget para(String text, {String? key}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        key: key == null ? null : ValueKey(key),
        style: theme.textTheme.bodyMedium,
      ),
    );
    Widget bullet(String label, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: text),
          ],
        ),
        style: theme.textTheme.bodyMedium,
      ),
    );

    Future<void> open(Uri uri) async {
      final messenger = ScaffoldMessenger.of(context);
      final opened = await ref.read(externalLinkOpenerProvider)(uri);
      if (!opened) {
        messenger.showSnackBar(
          SnackBar(content: Text('Couldn’t open the page. Visit $uri')),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Your privacy')),
      body: SafeArea(
        top: false,
        child: ListView(
          key: const ValueKey('privacy-screen'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            heading('privacy-calendar', 'Calendar'),
            para(
              'Perseveo doesn’t access your calendar. It doesn’t read, '
              'write or store your calendar events and never asks for '
              'calendar permission. The Week view in the app only shows '
              'your own plan and habits.',
              key: 'privacy-calendar-text',
            ),
            Text(
              'Not available yet: calendar sync is planned as an option. If '
              'it arrives, you’ll choose what gets written, and it will go '
              'only to your own calendar.',
              style: muted,
            ),
            heading('privacy-ads', 'Ads'),
            if (kIsWeb)
              para('The web version of Perseveo has no ads.')
            else ...[
              para(
                'Free accounts see small banner ads from Google AdMob on a '
                'few screens, never while a focus session runs. To show and '
                'measure ads '
                'and to stop fraud, Google may collect your device’s '
                'advertising ID, your IP address (and a rough location from '
                'it), device and app details, and how you interact with the '
                'ads. Perseveo never sends Google your goals, habits, plans '
                'or anything you type.',
              ),
              bullet(
                'Personalised ads',
                'use your advertising ID and activity to pick ads that '
                    'match your interests. In the EEA, UK and Switzerland '
                    'they need your consent, and on iPhone they need you to '
                    'allow tracking.',
              ),
              bullet(
                'Non-personalised ads',
                'are chosen from the app and a rough location only. You '
                    'get these if you say no to Google’s consent form (EEA, '
                    'UK, Switzerland) or, on iPhone, don’t allow tracking. '
                    'Google may still count views and clicks and check for '
                    'fraud.',
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(
                  'How to turn ad tracking off',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (adChoices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    key: const ValueKey('privacy-ad-choices'),
                    onPressed: () => adService.showPrivacyOptions(),
                    icon: const Text('🛡️'),
                    label: const Text('Change ad privacy choices'),
                  ),
                )
              else
                para(
                  'Where the law requires it (for example the EEA, UK and '
                  'some US states), an “Ad privacy choices” button appears '
                  'here and in Settings to reopen Google’s consent form.',
                ),
              bullet(
                'iPhone:',
                'Settings › Privacy & Security › Tracking, then turn off '
                    'Perseveo (or “Allow Apps to Request to Track”).',
              ),
              bullet(
                'Android:',
                'Settings › Privacy › Ads (on some phones Google › Ads, or '
                    'Security & privacy › More privacy settings › Ads), then '
                    '“Delete advertising ID” or “Reset advertising ID”.',
              ),
            ],
            // Perseveo Plus (docs/PLUS.md): only in builds that can sell it.
            if (purchasesAvailable) ...[
              heading('privacy-purchases', 'Perseveo Plus'),
              para(
                'If you subscribe, the App Store or Google Play takes the '
                'payment: Perseveo never sees your card details. RevenueCat, '
                'the service we use for subscriptions, receives your '
                'purchase receipts and keeps your subscription status, '
                'linked to your account id, never your email or name. '
                'Plus members see no ads.',
                key: 'privacy-purchases-text',
              ),
            ],
            heading('privacy-analytics', 'Analytics'),
            if (analyticsAvailable) ...[
              para(
                'Usage analytics help us see which parts of Perseveo help '
                'and fix crashes. They are never used for ads. Turn them '
                'off or on here or in Settings › Privacy.',
              ),
              const Card(margin: EdgeInsets.zero, child: AnalyticsSwitchTile()),
            ] else
              para(
                'This version of the app doesn’t send usage analytics.',
                key: 'privacy-analytics-off',
              ),
            heading('privacy-more', 'More'),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    key: const ValueKey('privacy-policy-link'),
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('Full privacy policy'),
                    subtitle: const Text('perseveo.csmf.ro/privacy'),
                    trailing: const Icon(Icons.open_in_new_rounded),
                    onTap: () => open(PerseveoLinks.privacyPolicy),
                  ),
                  ListTile(
                    key: const ValueKey('privacy-delete-account-link'),
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: const Text('Delete your account'),
                    subtitle: const Text(
                      'In the app: Profile › Delete account. Or on the web: '
                      'perseveo.csmf.ro/delete-account',
                    ),
                    trailing: const Icon(Icons.open_in_new_rounded),
                    onTap: () => open(PerseveoLinks.deleteAccount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
