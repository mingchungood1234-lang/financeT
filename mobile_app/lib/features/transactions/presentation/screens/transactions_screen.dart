import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/transaction_model.dart';
import '../providers/transaction_providers.dart';
import '../widgets/provider_filter_bar.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(transactionsProvider);
    final uncategorizedOnly = ref.watch(uncategorizedOnlyProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ledger'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search merchant, category, or ref no...',
                prefixIcon: Icon(Icons.search_rounded, color: AppTheme.secondaryText),
              ),
              onChanged: (value) => ref.read(searchQueryProvider.notifier).state = value,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: ProviderFilterBar(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Uncategorized Review'),
                  selected: uncategorizedOnly,
                  selectedColor: AppTheme.warningBg,
                  checkmarkColor: AppTheme.warningAmber,
                  avatar: Icon(
                    Icons.rate_review_outlined,
                    size: 17,
                    color: uncategorizedOnly ? AppTheme.warningAmber : AppTheme.secondaryText,
                  ),
                  onSelected: (val) =>
                      ref.read(uncategorizedOnlyProvider.notifier).state = val,
                ),
                const Spacer(),
                Text(
                  'Tap to edit • Swipe to tag',
                  style: theme.textTheme.labelSmall?.copyWith(color: AppTheme.secondaryText),
                ),
              ],
            ),
          ),
          Expanded(
            child: txAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return const Center(
                    child: Text(
                      'No matching transactions found.',
                      style: TextStyle(color: AppTheme.secondaryText),
                    ),
                  );
                }

                // Group transactions by date header
                final grouped = <String, List<FinanceTransaction>>{};
                final dateFmt = DateFormat('EEE, d MMM yyyy');
                for (final tx in items) {
                  final key = dateFmt.format(tx.occurredAt);
                  grouped.putIfAbsent(key, () => []).add(tx);
                }

                final keys = grouped.keys.toList();
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: keys.length,
                  itemBuilder: (context, idx) {
                    final dateLabel = keys[idx];
                    final dayItems = grouped[dateLabel]!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            dateLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: AppTheme.secondaryText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final tx in dayItems)
                          TransactionTile(
                            transaction: tx,
                            onRecategorize: (newCat) =>
                                ref.read(ledgerProvider.notifier).recategorize(tx.id, newCat),
                          ),
                      ],
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Failed to load ledger: $e')),
            ),
          ),
        ],
      ),
    );
  }
}
