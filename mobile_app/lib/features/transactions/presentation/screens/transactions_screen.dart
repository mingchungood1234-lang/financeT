import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/transaction_repository.dart';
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
        title: const Text('Transactions'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search merchant, category, or ref no...',
                prefixIcon: Icon(Icons.search_rounded),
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
                  avatar: const Icon(Icons.rate_review_outlined, size: 18),
                  onSelected: (val) =>
                      ref.read(uncategorizedOnlyProvider.notifier).state = val,
                ),
                const Spacer(),
                Text(
                  'Swipe left to recategorize',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: txAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return const Center(child: Text('No matching transactions found.'));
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final tx in dayItems)
                          TransactionTile(
                            transaction: tx,
                            onRecategorize: (newCat) async {
                              ref.read(localCategoryOverridesProvider.notifier).update(
                                    (state) => {...state, tx.id: newCat},
                                  );
                              await ref
                                  .read(transactionRepositoryProvider)
                                  .recategorize(transactionId: tx.id, category: newCat);
                            },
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
