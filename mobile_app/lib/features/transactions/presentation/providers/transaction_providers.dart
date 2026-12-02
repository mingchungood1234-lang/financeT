import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/providers.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/transaction_model.dart';

final selectedProviderFilterProvider = StateProvider<FinanceProvider?>((ref) => null);
final searchQueryProvider = StateProvider<String>((ref) => '');
final uncategorizedOnlyProvider = StateProvider<bool>((ref) => false);

final localCategoryOverridesProvider = StateProvider<Map<String, String>>((ref) => {});

final transactionsProvider = FutureProvider<List<FinanceTransaction>>((ref) async {
  final repo = ref.watch(transactionRepositoryProvider);
  final provider = ref.watch(selectedProviderFilterProvider);
  final search = ref.watch(searchQueryProvider);
  final uncategorizedOnly = ref.watch(uncategorizedOnlyProvider);
  final overrides = ref.watch(localCategoryOverridesProvider);

  final items = await repo.fetchTransactions(
    provider: provider,
    uncategorizedOnly: uncategorizedOnly,
    search: search,
  );

  return items.map((tx) {
    final override = overrides[tx.id];
    return override != null ? tx.copyWith(category: override) : tx;
  }).toList();
});

final monthlySummaryProvider = FutureProvider<MonthlyCashFlowSummary>((ref) async {
  final repo = ref.watch(transactionRepositoryProvider);
  final provider = ref.watch(selectedProviderFilterProvider);
  return repo.fetchMonthlySummary(provider: provider);
});
