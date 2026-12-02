import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/providers.dart';
import '../../../core/network/api_client.dart';
import '../domain/transaction_model.dart';

class TransactionRepository {
  TransactionRepository(this._dio);

  final Dio _dio;

  Future<List<FinanceTransaction>> fetchTransactions({
    FinanceProvider? provider,
    bool uncategorizedOnly = false,
    String? search,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/transactions',
        queryParameters: {
          if (provider != null) 'provider': provider.apiCode,
          if (uncategorizedOnly) 'uncategorizedOnly': 'true',
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final items = (response.data?['items'] as List<dynamic>? ?? [])
          .map((e) => FinanceTransaction.fromJson(e as Map<String, dynamic>))
          .toList();
      return items;
    } catch (_) {
      return _sampleTransactions(
        provider: provider,
        uncategorizedOnly: uncategorizedOnly,
        search: search,
      );
    }
  }

  Future<MonthlyCashFlowSummary> fetchMonthlySummary({
    FinanceProvider? provider,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/analytics/summary',
        queryParameters: {
          if (provider != null) 'provider': provider.apiCode,
        },
      );
      return MonthlyCashFlowSummary.fromJson(response.data!);
    } catch (_) {
      return _sampleSummary(provider: provider);
    }
  }

  Future<void> recategorize({
    required String transactionId,
    required String category,
  }) async {
    try {
      await _dio.patch(
        '/api/v1/transactions/$transactionId',
        data: {'category': category},
      );
    } catch (_) {
      // Allow optimistic local UI updates when running offline/demo mode
    }
  }

  Future<Map<String, dynamic>> uploadStatement({
    required String filePath,
    required String filename,
    required FinanceProvider provider,
  }) async {
    final formData = FormData.fromMap({
      'provider': provider.apiCode,
      'file': await MultipartFile.fromFile(filePath, filename: filename),
    });

    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/ingest/statement',
      data: formData,
    );
    return response.data ?? {};
  }

  List<FinanceTransaction> _sampleTransactions({
    FinanceProvider? provider,
    bool uncategorizedOnly = false,
    String? search,
  }) {
    final now = DateTime.now();
    final all = [
      FinanceTransaction(
        id: 'demo-1',
        provider: FinanceProvider.tng,
        direction: TransactionDirection.outflow,
        amount: 14.50,
        currency: 'MYR',
        myrEquivalent: 14.50,
        merchantOrCounterparty: 'ZUS COFFEE KLCC',
        category: 'Food & Dining',
        sourceChannel: 'ANDROID_PUSH',
        occurredAt: now.subtract(const Duration(hours: 2)),
        referenceNo: 'TNG202611150091',
      ),
      FinanceTransaction(
        id: 'demo-2',
        provider: FinanceProvider.cimb,
        direction: TransactionDirection.internalTransfer,
        amount: 100.00,
        currency: 'MYR',
        myrEquivalent: 100.00,
        merchantOrCounterparty: 'TOUCH N GO EWALLET (Paired Reload)',
        category: 'Wallet Reload / Transfer',
        sourceChannel: 'EMAIL',
        occurredAt: now.subtract(const Duration(hours: 5)),
        pairedTransactionId: 'demo-2b',
      ),
      FinanceTransaction(
        id: 'demo-3',
        provider: FinanceProvider.wise,
        direction: TransactionDirection.outflow,
        amount: 12.50,
        currency: 'USD',
        myrEquivalent: 55.63,
        merchantOrCounterparty: 'OPENAI CHATGPT',
        category: 'Bills & Utilities',
        sourceChannel: 'IOS_SHORTCUT',
        occurredAt: now.subtract(const Duration(hours: 9)),
      ),
      FinanceTransaction(
        id: 'demo-4',
        provider: FinanceProvider.hlb,
        direction: TransactionDirection.outflow,
        amount: 68.50,
        currency: 'MYR',
        myrEquivalent: 68.50,
        merchantOrCounterparty: 'JAYA GROCER INTERMARK',
        category: 'Groceries',
        sourceChannel: 'ANDROID_PUSH',
        occurredAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      FinanceTransaction(
        id: 'demo-5',
        provider: FinanceProvider.tng,
        direction: TransactionDirection.inflow,
        amount: 45.00,
        currency: 'MYR',
        myrEquivalent: 45.00,
        merchantOrCounterparty: 'AHMAD FARHAN BIN ALI',
        category: 'Uncategorized',
        sourceChannel: 'ANDROID_PUSH',
        occurredAt: now.subtract(const Duration(days: 1, hours: 6)),
      ),
      FinanceTransaction(
        id: 'demo-6',
        provider: FinanceProvider.cimb,
        direction: TransactionDirection.inflow,
        amount: 5800.00,
        currency: 'MYR',
        myrEquivalent: 5800.00,
        merchantOrCounterparty: 'ACME TECH SALARY PAYROLL',
        category: 'Salary & Income',
        sourceChannel: 'EMAIL',
        occurredAt: now.subtract(const Duration(days: 3)),
      ),
    ];

    return all.where((tx) {
      if (provider != null && tx.provider != provider) return false;
      if (uncategorizedOnly &&
          (tx.category != 'Uncategorized' ||
              tx.direction == TransactionDirection.internalTransfer)) {
        return false;
      }
      if (search != null && search.trim().isNotEmpty) {
        final q = search.toLowerCase();
        if (!tx.merchantOrCounterparty.toLowerCase().contains(q) &&
            !tx.category.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  MonthlyCashFlowSummary _sampleSummary({FinanceProvider? provider}) {
    final txs = _sampleTransactions(provider: provider);
    double inflow = 0;
    double outflow = 0;
    double internalVol = 0;
    int uncategorized = 0;
    final catMap = <String, double>{};

    for (final tx in txs) {
      if (tx.direction == TransactionDirection.internalTransfer) {
        internalVol += tx.myrEquivalent;
        continue;
      }
      if (tx.category == 'Uncategorized') uncategorized++;
      if (tx.direction == TransactionDirection.inflow) {
        inflow += tx.myrEquivalent;
      } else {
        outflow += tx.myrEquivalent;
        catMap[tx.category] = (catMap[tx.category] ?? 0) + tx.myrEquivalent;
      }
    }

    final breakdown = catMap.entries
        .map(
          (e) => CategorySlice(
            category: e.key,
            amount: e.value,
            percentage: outflow > 0 ? (e.value / outflow) * 100 : 0,
          ),
        )
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    return MonthlyCashFlowSummary(
      month: '2026-12',
      totalInflow: inflow,
      totalOutflow: outflow,
      netCashFlow: inflow - outflow,
      internalTransferVolume: internalVol,
      uncategorizedCount: uncategorized,
      categoryBreakdown: breakdown,
      dailyTrend: const [
        DailyCashFlowPoint(date: '2026-11-26', inflow: 0, outflow: 42),
        DailyCashFlowPoint(date: '2026-11-27', inflow: 0, outflow: 85),
        DailyCashFlowPoint(date: '2026-11-28', inflow: 5800, outflow: 64),
        DailyCashFlowPoint(date: '2026-11-29', inflow: 0, outflow: 120),
        DailyCashFlowPoint(date: '2026-11-30', inflow: 45, outflow: 68.5),
        DailyCashFlowPoint(date: '2026-12-01', inflow: 0, outflow: 55.6),
        DailyCashFlowPoint(date: '2026-12-02', inflow: 0, outflow: 14.5),
      ],
    );
  }
}

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(apiClientProvider));
});
