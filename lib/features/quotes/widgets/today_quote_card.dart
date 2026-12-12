import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../quotes_providers.dart';
import 'quote_widgets.dart';

/// Today's quote on the Today tab: a calm card in the theme's colours
/// (light and dark) with the text, the author and a heart toggle. Tapping
/// it opens the Quotes screen.
///
/// Renders nothing (no gap, no error) while there is no quote to show:
/// the first load, offline without a cached quote, the quotes function
/// failing, or no quotes on the server. A cached quote shows offline.
class TodayQuoteCard extends ConsumerWidget {
  const TodayQuoteCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daily = ref.watch(todayQuoteProvider).value;
    if (daily == null) return const SizedBox.shrink();
    final quote = daily.quote;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      key: const ValueKey('today-quote-card'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.quotes),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quote of the day',
                      style: theme.textTheme.labelLarge?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 6),
                    Text('“${quote.text}”', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      quote.attribution,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: muted,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              QuoteLoveButton(quote: quote, keyPrefix: 'today-card', color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
