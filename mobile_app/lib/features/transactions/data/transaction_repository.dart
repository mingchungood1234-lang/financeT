import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/providers.dart';
import '../../../core/network/api_client.dart';
import '../domain/transaction_model.dart';

class TransactionRepository {
  TransactionRepository(this._dio);

  final Dio _dio;

  static const Map<String, double> _fxToMyr = {
    'MYR': 1.0,
    'USD': 4.45,
    'SGD': 3.31,
    'EUR': 4.82,
    'GBP': 5.65,
  };

  double convertToMyr(double amount, String currency) {
    final rate = _fxToMyr[currency.toUpperCase()] ?? 1.0;
    return double.parse((amount * rate).toStringAsFixed(2));
  }

  Future<List<FinanceTransaction>> fetchAllTransactions() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/transactions',
        queryParameters: {'limit': 200},
      );
      return (response.data?['items'] as List<dynamic>? ?? [])
          .map((e) => FinanceTransaction.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _seedDemoTransactions();
    }
  }

  Future<FinanceTransaction> createManualTransaction({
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
    final myr = convertToMyr(amount, currency);
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/transactions',
        data: {
          'provider': provider.apiCode,
          if (toProvider != null) 'toProvider': toProvider.apiCode,
          'direction': direction.apiValue,
          'amount': amount,
          'currency': currency,
          'merchantOrCounterparty': merchantOrCounterparty,
          'category': category,
          'occurredAt': occurredAt.toUtc().toIso8601String(),
          if (referenceNo != null && referenceNo.isNotEmpty) 'referenceNo': referenceNo,
        },
      );
      final txJson = response.data?['transaction'] as Map<String, dynamic>?;
      if (txJson != null) {
        return FinanceTransaction.fromJson(txJson);
      }
    } catch (_) {
      // Offline/demo fallback returns optimistic local entity
    }

    return FinanceTransaction(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      provider: provider,
      direction: direction,
      amount: amount,
      currency: currency,
      myrEquivalent: myr,
      merchantOrCounterparty: merchantOrCounterparty,
      category: direction == TransactionDirection.internalTransfer
          ? 'Wallet Reload / Transfer'
          : category,
      sourceChannel: 'MANUAL',
      occurredAt: occurredAt,
      referenceNo: referenceNo,
      transferLeg: direction == TransactionDirection.internalTransfer ? 'DEBIT' : null,
    );
  }

  Future<void> updateTransaction(FinanceTransaction updated) async {
    try {
      await _dio.patch(
        '/api/v1/transactions/${updated.id}',
        data: {
          'provider': updated.provider.apiCode,
          'direction': updated.direction.apiValue,
          'amount': updated.amount,
          'currency': updated.currency,
          'category': updated.category,
          'merchantOrCounterparty': updated.merchantOrCounterparty,
          'occurredAt': updated.occurredAt.toUtc().toIso8601String(),
          if (updated.referenceNo != null) 'referenceNo': updated.referenceNo,
        },
      );
    } catch (_) {
      // Optimistic local state still updates cleanly when offline
    }
  }

  Future<void> deleteTransaction(String transactionId) async {
    try {
      await _dio.delete('/api/v1/transactions/$transactionId');
    } catch (_) {
      // Optimistic local state still removes cleanly when offline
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
      // Optimistic local update handles offline/demo mode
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

  List<FinanceTransaction> _seedDemoTransactions() {
    final now = DateTime.now();
    return [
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
        transferLeg: 'DEBIT',
      ),
      FinanceTransaction(
        id: 'demo-2b',
        provider: FinanceProvider.tng,
        direction: TransactionDirection.internalTransfer,
        amount: 100.00,
        currency: 'MYR',
        myrEquivalent: 100.00,
        merchantOrCounterparty: 'Reload via FPX CIMB',
        category: 'Wallet Reload / Transfer',
        sourceChannel: 'ANDROID_PUSH',
        occurredAt: now.subtract(const Duration(hours: 5)),
        pairedTransactionId: 'demo-2',
        transferLeg: 'CREDIT',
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
      FinanceTransaction(
        id: 'demo-7',
        provider: FinanceProvider.cash,
        direction: TransactionDirection.outflow,
        amount: 12.00,
        currency: 'MYR',
        myrEquivalent: 12.00,
        merchantOrCounterparty: 'NASI LEMAK VILLAGE PARK',
        category: 'Food & Dining',
        sourceChannel: 'MANUAL',
        occurredAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }
}

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(apiClientProvider));
});
