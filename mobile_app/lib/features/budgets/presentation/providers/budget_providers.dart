import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../transactions/domain/transaction_model.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../data/budget_repository.dart';
import '../../domain/budget_model.dart';

class BudgetLimitsNotifier extends StateNotifier<Map<String, double>> {
  BudgetLimitsNotifier(this._repo)
      : super(const {
          'Food & Dining': 600.0,
          'Groceries': 500.0,
          'Bills & Utilities': 400.0,
          'Transport & Tolls': 300.0,
        }) {
    _load();
  }

  final BudgetRepository _repo;

  Future<void> _load() async {
    final limits = await _repo.fetchBudgetLimits();
    if (!mounted) return;
    state = limits;
  }

  Future<void> setBudget(String category, double monthlyLimit) async {
    state = {...state, category: monthlyLimit};
    await _repo.upsertBudget(category: category, monthlyLimit: monthlyLimit);
  }

  void removeBudget(String category) {
    final next = Map<String, double>.from(state)..remove(category);
    state = next;
  }
}

final budgetLimitsProvider =
    StateNotifierProvider<BudgetLimitsNotifier, Map<String, double>>((ref) {
  return BudgetLimitsNotifier(ref.watch(budgetRepositoryProvider));
});

/// Combines user's monthly category budget limits with live OUTFLOW spend
/// across both manual and auto-captured transactions (excluding INTERNAL_TRANSFER).
final monthlyBudgetsProvider = Provider<List<CategoryBudget>>((ref) {
  final limits = ref.watch(budgetLimitsProvider);
  final ledger = ref.watch(ledgerProvider).valueOrNull ?? [];
  final month = DateFormat('yyyy-MM').format(DateTime.now());

  final spentByCategory = <String, double>{};
  for (final tx in ledger) {
    if (tx.direction != TransactionDirection.outflow) continue;
    spentByCategory[tx.category] = (spentByCategory[tx.category] ?? 0.0) + tx.myrEquivalent;
  }

  final list = limits.entries
      .map(
        (e) => CategoryBudget(
          id: 'budget-${e.key}',
          category: e.key,
          month: month,
          monthlyLimit: e.value,
          spent: double.parse((spentByCategory[e.key] ?? 0.0).toStringAsFixed(2)),
        ),
      )
      .toList()
    ..sort((a, b) => b.percentUsed.compareTo(a.percentUsed));

  return list;
});
