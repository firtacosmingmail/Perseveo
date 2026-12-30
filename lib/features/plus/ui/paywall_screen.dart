import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/links/external_links.dart';
import '../../../core/router/app_routes.dart';
import '../plus_constants.dart';
import '../plus_models.dart';
import '../plus_status.dart';
import '../purchases_service.dart';

/// `/plus?from=` → the analytics source.
PaywallSource paywallSourceFor(String? from) => switch (from) {
  AppRoutes.plusFromSettings => PaywallSource.settings,
  AppRoutes.plusFromProjectLimit => PaywallSource.projectLimit,
  AppRoutes.plusFromWeekThree => PaywallSource.weekThree,
  _ => PaywallSource.link,
};

/// "2 weeks", "1 week", "3 days".
String trialLengthText(int days) {
  if (days % 7 == 0) {
    final weeks = days ~/ 7;
    return weeks == 1 ? '1 week' : '$weeks weeks';
  }
  return days == 1 ? '1 day' : '$days days';
}

String _per(PlusPeriod p) => p == PlusPeriod.annual ? 'year' : 'month';

/// The Perseveo Plus screen (`/plus`, deep link `perseveo://plus`,
/// docs/PLUS.md): what Plus gives, both packages with the store's price,
/// the free-trial line, Restore, Terms and Privacy, and Apple's
/// auto-renewal wording. Never shows ads. With Plus active it shows the
/// plan and "Manage subscription" instead of the packages.
class PaywallScreen extends ConsumerStatefulWidget {
  final PaywallSource source;

  /// The kind of locked home-screen widget whose tap opened this screen
  /// (`perseveo://plus?widget=<kind>`), or `null`.
  final String? lockedWidget;

  const PaywallScreen({
    super.key,
    this.source = PaywallSource.link,
    this.lockedWidget,
  });

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  bool _loading = false;
  PlusOffering? _offering;
  String? _loadError;
  PlusPeriod _selected = PlusPeriod.annual;

  /// A purchase or restore is running.
  bool _busy = false;

  /// The outcome of the last purchase / restore, shown under the button.
  String? _message;

  PurchasesService get _service => ref.read(purchasesServiceProvider);

  @override
  void initState() {
    super.initState();
    final analytics = ref.read(analyticsProvider);
    final locked = widget.lockedWidget;
    if (locked != null) analytics.widgetLockedTap(locked);
    analytics.paywallShown(widget.source);
    if (_service.isAvailable) {
      _load();
      ref.read(plusControllerProvider.notifier).refresh();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final offering = await _service.offering();
      if (!mounted) return;
      setState(() {
        _offering = offering;
        _loading = false;
        if (offering != null && offering.annual == null) {
          _selected = PlusPeriod.monthly;
        }
      });
    } on PurchasesException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.code;
      });
    }
  }

  PlusPackage? get _selectedPackage => _selected == PlusPeriod.annual
      ? (_offering?.annual ?? _offering?.monthly)
      : (_offering?.monthly ?? _offering?.annual);

  PlusPackageKind _kind(PlusPackage p) => p.period == PlusPeriod.annual
      ? PlusPackageKind.annual
      : PlusPackageKind.monthly;

  Future<void> _purchase() async {
    final package = _selectedPackage;
    if (package == null || _busy) return;
    final analytics = ref.read(analyticsProvider);
    final kind = _kind(package);
    analytics.purchaseStarted(kind);
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await _service.purchase(package);
    if (!mounted) return;
    switch (outcome) {
      case PurchaseCompleted(:final customer):
        analytics.purchaseCompleted(
          kind,
          trial: customer.inTrial || package.hasFreeTrial,
        );
        await ref.read(plusControllerProvider.notifier).applyCustomer(customer);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _message = 'Welcome to Perseveo Plus. Thank you!';
        });
      case PurchaseCancelled():
        analytics.purchaseCancelled(kind);
        setState(() => _busy = false);
      case PurchaseFailed(:final code):
        analytics.purchaseFailed(kind, code: code);
        setState(() {
          _busy = false;
          _message = code == 'payment_pending_error'
              ? 'Your purchase is waiting for approval. Plus starts as '
                    'soon as it goes through.'
              : 'The purchase didn\'t go through. Please try again.';
        });
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final customer = await _service.restore();
      await ref.read(plusControllerProvider.notifier).applyCustomer(customer);
      ref.read(analyticsProvider).restoreCompleted(plus: customer.plusActive);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = customer.plusActive
            ? 'Perseveo Plus restored.'
            : 'No Perseveo Plus subscription was found for this store '
                  'account.';
      });
    } on PurchasesException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message =
            'Purchases could not be restored. Check your connection and '
            'try again.';
      });
    }
  }

  Future<void> _manage(PlusCustomer customer) async {
    final url =
        customer.managementUrl ??
        (defaultTargetPlatform == TargetPlatform.iOS
            ? PlusLinks.appStoreSubscriptions
            : PlusLinks.playSubscriptions);
    await ref.read(externalLinkOpenerProvider)(Uri.parse(url));
  }

  void _open(Uri uri) => ref.read(externalLinkOpenerProvider)(uri);

  @override
  Widget build(BuildContext context) {
    final plus = ref.watch(plusControllerProvider);
    final available = ref.watch(purchasesServiceProvider).isAvailable;
    final theme = Theme.of(context);

    final Widget offer;
    if (!available) {
      offer = _Notice(
        key: const ValueKey('paywall-unavailable'),
        icon: Icons.info_outline_rounded,
        text: kIsWeb
            ? 'Perseveo Plus is available in the iOS and Android apps.'
            : 'Purchases are not available in this build.',
      );
    } else if (plus.isPlus) {
      offer = _SubscribedCard(
        customer: plus.customer,
        onManage: () => _manage(plus.customer),
      );
    } else if (_loading) {
      offer = const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: CircularProgressIndicator(key: ValueKey('paywall-loading')),
        ),
      );
    } else if (_loadError != null || _offering == null) {
      offer = Column(
        key: const ValueKey('paywall-load-error'),
        children: [
          _Notice(
            icon: Icons.cloud_off_rounded,
            text: _loadError != null
                ? 'The prices could not be loaded. Check your connection '
                      'and try again.'
                : 'Perseveo Plus is not available right now. Please try '
                      'again later.',
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const ValueKey('paywall-retry'),
            onPressed: _load,
            child: const Text('Try again'),
          ),
        ],
      );
    } else {
      offer = _Packages(
        offering: _offering!,
        selected: _selectedPackage!,
        busy: _busy,
        onSelect: (p) => setState(() => _selected = p.period),
        onPurchase: _purchase,
      );
    }

    final message = _message;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('paywall-close'),
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.today),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              key: const ValueKey('paywall'),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  size: 44,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  'Perseveo Plus',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Room for every goal you\'re working on.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                const _Benefits(),
                const SizedBox(height: 20),
                offer,
                if (message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    message,
                    key: const ValueKey('paywall-message'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                if (available) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    key: const ValueKey('paywall-restore'),
                    onPressed: _busy ? null : _restore,
                    child: const Text('Restore purchases'),
                  ),
                ],
                if (available && !plus.isPlus && _selectedPackage != null)
                  _RenewalTerms(package: _selectedPackage!),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      key: const ValueKey('paywall-terms'),
                      onPressed: () => _open(PerseveoLinks.terms),
                      child: const Text('Terms of Use'),
                    ),
                    Text('·', style: theme.textTheme.bodyMedium),
                    TextButton(
                      key: const ValueKey('paywall-privacy'),
                      onPressed: () => _open(PerseveoLinks.privacyPolicy),
                      child: const Text('Privacy Policy'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Benefits extends StatelessWidget {
  const _Benefits();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(IconData icon, String title, String subtitle) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              icon,
              size: 20,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      key: const ValueKey('paywall-benefits'),
      children: [
        row(
          Icons.all_inclusive_rounded,
          'Unlimited projects',
          'Work on as many goals as you like. Free has one project.',
        ),
        row(Icons.block_rounded, 'No ads', 'A quieter app, everywhere.'),
        row(
          Icons.widgets_rounded,
          'Every home-screen widget',
          'Today, Work split and Focus at a glance.',
        ),
        row(
          Icons.timer_rounded,
          'The Pomodoro widget',
          'Start a focus countdown right from your home screen.',
        ),
      ],
    );
  }
}

class _Packages extends StatelessWidget {
  final PlusOffering offering;
  final PlusPackage selected;
  final bool busy;
  final ValueChanged<PlusPackage> onSelect;
  final VoidCallback onPurchase;

  const _Packages({
    required this.offering,
    required this.selected,
    required this.busy,
    required this.onSelect,
    required this.onPurchase,
  });

  @override
  Widget build(BuildContext context) {
    final saving = offering.annualSavingPercent;
    final trial = selected.freeTrialDays;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in offering.packages)
          _PackageTile(
            package: p,
            selected: p.id == selected.id,
            badge: p.period == PlusPeriod.annual && saving != null
                ? 'Save $saving%'
                : null,
            onTap: busy ? null : () => onSelect(p),
          ),
        const SizedBox(height: 12),
        FilledButton(
          key: const ValueKey('paywall-buy'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: busy ? null : onPurchase,
          child: busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    key: ValueKey('paywall-busy'),
                    strokeWidth: 2.5,
                  ),
                )
              : Text(
                  trial != null && trial > 0
                      ? 'Start ${trialLengthText(trial)} free'
                      : 'Subscribe',
                ),
        ),
      ],
    );
  }
}

class _PackageTile extends StatelessWidget {
  final PlusPackage package;
  final bool selected;
  final String? badge;
  final VoidCallback? onTap;

  const _PackageTile({
    required this.package,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final annual = package.period == PlusPeriod.annual;
    final trial = package.freeTrialDays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('paywall-package-${package.period.name}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            annual ? 'Yearly' : 'Monthly',
                            style: theme.textTheme.titleMedium,
                          ),
                          if (badge != null)
                            Container(
                              key: const ValueKey('paywall-saving'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.tertiaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badge!,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onTertiaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${package.priceString} / ${_per(package.period)}',
                        key: ValueKey('paywall-price-${package.period.name}'),
                        style: theme.textTheme.bodyLarge,
                      ),
                      if (trial != null && trial > 0)
                        Text(
                          '${_capitalize(trialLengthText(trial))} free, then '
                          '${package.priceString} / ${_per(package.period)}',
                          key: ValueKey('paywall-trial-${package.period.name}'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Apple's required subscription wording (Guideline 3.1.2) for the selected
/// package, and the store-specific way to cancel.
class _RenewalTerms extends StatelessWidget {
  final PlusPackage package;

  const _RenewalTerms({required this.package});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final account = ios ? 'Apple Account' : 'Google Play account';
    final settings = ios
        ? 'your Apple Account settings (Settings › your name › Subscriptions)'
        : 'Google Play (Payments & subscriptions › Subscriptions)';
    final per = _per(package.period);
    final trial = package.freeTrialDays;
    final trialText = trial != null && trial > 0
        ? 'The ${trialLengthText(trial)} free trial converts to a paid '
              'subscription unless you cancel at least 24 hours before it '
              'ends. '
        : '';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Perseveo Plus ${per == 'year' ? 'Yearly' : 'Monthly'}: '
        '${package.priceString} per $per. $trialText'
        'Payment is charged to your $account when you confirm the purchase'
        '${trialText.isEmpty ? '' : ' (after the free trial)'}. '
        'The subscription renews automatically for the same price and '
        'period unless it is cancelled at least 24 hours before the end of '
        'the current period; your account is charged for the renewal within '
        '24 hours before that. Manage or cancel any time in $settings.',
        key: const ValueKey('paywall-renewal-terms'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SubscribedCard extends StatelessWidget {
  final PlusCustomer customer;
  final VoidCallback onManage;

  const _SubscribedCard({required this.customer, required this.onManage});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = customer.expiresAt;
    final date = end == null ? null : DateFormat.yMMMd().format(end.toLocal());
    final detail = customer.inTrial
        ? (date == null ? 'Free trial' : 'Free trial until $date')
        : (date == null ? null : 'Renews or ends on $date');
    return Card(
      key: const ValueKey('paywall-subscribed'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You have Perseveo Plus',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton(
              key: const ValueKey('paywall-manage'),
              onPressed: onManage,
              child: const Text('Manage subscription'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Notice({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}
