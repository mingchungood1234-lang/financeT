import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/providers.dart';
import '../../data/transaction_repository.dart';
import '../../domain/transaction_model.dart';

final selectedProviderFilterProvider = StateProvider<FinanceProvider?>((ref) => null);
final searchQueryProvider = StateProvider<String>((ref) => '');
final uncategorizedOnlyProvider = StateProvider<bool>((ref) => false);

/// Master ledger controller supporting both automated captures and manual Quick-Add,
/// full edit, recategorization, and deletion with instant reactive balance recalculation.
class LedgerNotifier extends StateNotifier<AsyncValue<List<FinanceTransaction>>> {
  LedgerNotifier(this._repo) : super(const AsyncValue.loading()) {
    refresh();
  }

  final TransactionRepository _repo;

  Future<void> refresh() async {
    try {
      final items = await _repo.fetchAllTransactions();
      items.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      if (!mounted) return;
      state = AsyncValue.data(items);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> addManual({
    required FinanceProvider provider,
    FinanceProvider? toProvider,
    required TransactionDirection direction,
    required double amount,
    required String currency,
    required String merchantOrCounterparty,
    required String category,
    required DateTime occurredAt,
    String? referenceNo,
  }) async {
    final created = await _repo.createManualTransaction(
      provider: provider,
      toProvider: toProvider,
      direction: direction,
      amount: amount,
      currency: currency,
      merchantOrCounterparty: merchantOrCounterparty,
      category: category,
      occurredAt: occurredAt,
      referenceNo: referenceNo,
    );

    final current = List<FinanceTransaction>.from(state.valueOrNull ?? []);
    current.insert(0, created);

    // Mirror paired credit leg locally when offline/demo for instant balance recalculation
    if (direction == TransactionDirection.internalTransfer &&
        toProvider != null &&
        toProvider != provider &&
        created.id.startsWith('local-')) {
      current.insert(
        0,
        FinanceTransaction(
          id: '${created.id}-credit',
          provider: toProvider,
          direction: TransactionDirection.internalTransfer,
          amount: created.amount,
          currency: created.currency,
          myrEquivalent: created.myrEquivalent,
          merchantOrCounterparty: 'Transfer from ${provider.displayName}',
          category: 'Wallet Reload / Transfer',
          sourceChannel: 'MANUAL',
          occurredAt: created.occurredAt,
          pairedTransactionId: created.id,
          transferLeg: 'CREDIT',
        ),
      );
    }

    current.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    state = AsyncValue.data(current);
  }

  Future<void> updateEntry(FinanceTransaction updated) async {
    final myr = _repo.convertToMyr(updated.amount, updated.currency);
    final normalized = updated.copyWith(myrEquivalent: myr);

    final current = List<FinanceTransaction>.from(state.valueOrNull ?? []);
    final idx = current.indexWhere((t) => t.id == normalized.id);
    if (idx >= 0) {
      current[idx] = normalized;
      current.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      state = AsyncValue.data(current);
    }

    await _repo.updateTransaction(normalized);
  }

  Future<void> recategorize(String id, String newCategory) async {
    final current = List<FinanceTransaction>.from(state.valueOrNull ?? []);
    final idx = current.indexWhere((t) => t.id == id);
    if (idx >= 0) {
      current[idx] = current[idx].copyWith(category: newCategory);
      state = AsyncValue.data(current);
    }
    await _repo.recategorize(transactionId: id, category: newCategory);
  }

  Future<void> deleteEntry(String id) async {
    final current = List<FinanceTransaction>.from(state.valueOrNull ?? []);
    current.removeWhere((t) => t.id == id);
    state = AsyncValue.data(current);
    await _repo.deleteTransaction(id);
  }
}

final ledgerProvider =
    StateNotifierProvider<LedgerNotifier, AsyncValue<List<FinanceTransaction>>>((ref) {
  return LedgerNotifier(ref.watch(transactionRepositoryProvider));
});

final transactionsProvider = Provider<AsyncValue<List<FinanceTransaction>>>((ref) {
  final ledgerAsync = ref.watch(ledgerProvider);
  final provider = ref.watch(selectedProviderFilterProvider);
  final search = ref.watch(searchQueryProvider).trim().toLowerCase();
  final uncategorizedOnly = ref.watch(uncategorizedOnlyProvider);

  return ledgerAsync.whenData((items) {
    return items.where((tx) {
      if (provider != null && tx.provider != provider) return false;
      if (uncategorizedOnly &&
          (tx.category != 'Uncategorized' ||
              tx.direction == TransactionDirection.internalTransfer)) {
        return false;
      }
      if (search.isNotEmpty) {
        final matchMerchant = tx.merchantOrCounterparty.toLowerCase().contains(search);
        final matchCat = tx.category.toLowerCase().contains(search);
        final matchRef = (tx.referenceNo ?? '').toLowerCase().contains(search);
        if (!matchMerchant && !matchCat && !matchRef) return false;
      }
      return true;
    }).toList();
  });
});

/// Reactive summary & automatic balance recalculation derived from the live ledger.
/// Automatically excludes INTERNAL_TRANSFER reloads from inflow & outflow totals.
final monthlySummaryProvider = Provider<AsyncValue<MonthlyCashFlowSummary>>((ref) {
  final ledgerAsync = ref.watch(ledgerProvider);
  final selectedProvider = ref.watch(selectedProviderFilterProvider);

  return ledgerAsync.whenData((allItems) {
    final now = DateTime.now();
    final monthLabel = DateFormat('yyyy-MM').format(now);

    // 1. Compute live balance per account across ALL transactions
    final balanceByProvider = <FinanceProvider, double>{
      for (final p in FinanceProvider.values) p: 0.0,
    };
    final countByProvider = <FinanceProvider, int>{
      for (final p in FinanceProvider.values) p: 0,
    };
    final lastSyncByProvider = <FinanceProvider, DateTime?>{};

    for (final tx in allItems) {
      countByProvider[tx.provider] = (countByProvider[tx.provider] ?? 0) + 1;
      final existingSync = lastSyncByProvider[tx.provider];
      if (existingSync == null || tx.occurredAt.isAfter(existingSync)) {
        lastSyncByProvider[tx.provider] = tx.occurredAt;
      }

      double delta;
      if (tx.direction == TransactionDirection.inflow) {
        delta = tx.myrEquivalent;
      } else if (tx.direction == TransactionDirection.outflow) {
        delta = -tx.myrEquivalent;
      } else {
        delta = tx.transferLeg == 'DEBIT' ? -tx.myrEquivalent : tx.myrEquivalent;
      }
      balanceByProvider[tx.provider] = (balanceByProvider[tx.provider] ?? 0.0) + delta;
    }

    // 2. Compute filtered cash flow summary (excluding INTERNAL_TRANSFER)
    final filtered = selectedProvider == null
        ? allItems
        : allItems.where((t) => t.provider == selectedProvider).toList();

    double totalInflow = 0;
    double totalOutflow = 0;
    double internalTransferVolume = 0;
    int uncategorizedCount = 0;
    final categoryTotals = <String, double>{};
    final dailyTotals = <String, ({double inflow, double outflow})>{};

    // Pre-populate last 7 days so trend chart always has clean continuous points
    for (var i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      dailyTotals[DateFormat('yyyy-MM-dd').format(d)] = (inflow: 0.0, outflow: 0.0);
    }

    for (final tx in filtered) {
      if (tx.category == 'Uncategorized' &&
          tx.direction != TransactionDirection.internalTransfer) {
        uncategorizedCount += 1;
      }

      if (tx.direction == TransactionDirection.internalTransfer) {
        // Count debit leg (or standalone reload) once so paired reloads don't double-report volume
        if (tx.transferLeg != 'CREDIT') {
          internalTransferVolume += tx.myrEquivalent;
        }
        continue;
      }

      final dayKey = DateFormat('yyyy-MM-dd').format(tx.occurredAt);
      final prevDay = dailyTotals[dayKey];

      if (tx.direction == TransactionDirection.inflow) {
        totalInflow += tx.myrEquivalent;
        if (prevDay != null) {
          dailyTotals[dayKey] = (
            inflow: prevDay.inflow + tx.myrEquivalent,
            outflow: prevDay.outflow,
          );
        }
      } else {
        totalOutflow += tx.myrEquivalent;
        categoryTotals[tx.category] = (categoryTotals[tx.category] ?? 0.0) + tx.myrEquivalent;
        if (prevDay != null) {
          dailyTotals[dayKey] = (
            inflow: prevDay.inflow,
            outflow: prevDay.outflow + tx.myrEquivalent,
          );
        }
      }
    }

    final breakdown = categoryTotals.entries
        .map(
          (e) => CategorySlice(
            category: e.key,
            amount: double.parse(e.value.toStringAsFixed(2)),
            percentage: totalOutflow > 0
                ? double.parse(((e.value / totalOutflow) * 100).toStringAsFixed(1))
                : 0,
          ),
        )
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    final dailyTrend = dailyTotals.entries
        .map(
          (e) => DailyCashFlowPoint(
            date: e.key,
            inflow: double.parse(e.value.inflow.toStringAsFixed(2)),
            outflow: double.parse(e.value.outflow.toStringAsFixed(2)),
          ),
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final providerBalances = FinanceProvider.values
        .map(
          (p) => ProviderBalance(
            provider: p,
            balance: double.parse((balanceByProvider[p] ?? 0.0).toStringAsFixed(2)),
            transactionCount: countByProvider[p] ?? 0,
            lastSyncedAt: lastSyncByProvider[p],
          ),
        )
        .toList();

    return MonthlyCashFlowSummary(
      month: monthLabel,
      totalInflow: double.parse(totalInflow.toStringAsFixed(2)),
      totalOutflow: double.parse(totalOutflow.toStringAsFixed(2)),
      netCashFlow: double.parse((totalInflow - totalOutflow).toStringAsFixed(2)),
      internalTransferVolume: double.parse(internalTransferVolume.toStringAsFixed(2)),
      uncategorizedCount: uncategorizedCount,
      categoryBreakdown: breakdown,
      dailyTrend: dailyTrend,
      providerBalances: providerBalances,
    );
  });
});
