import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_client.dart';
import '../domain/budget_model.dart';

class BudgetRepository {
  BudgetRepository(this._dio);

  final Dio _dio;

  String currentMonth() => DateFormat('yyyy-MM').format(DateTime.now());

  Future<Map<String, double>> fetchBudgetLimits({String? month}) async {
    final targetMonth = month ?? currentMonth();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/budgets',
        queryParameters: {'month': targetMonth},
      );
      final items = (response.data?['items'] as List<dynamic>? ?? [])
          .map((e) => CategoryBudget.fromJson(e as Map<String, dynamic>))
          .toList();
      if (items.isNotEmpty) {
        return {for (final b in items) b.category: b.monthlyLimit};
      }
    } catch (_) {
      // Fallback defaults when running offline/demo mode
    }

    return const {
      'Food & Dining': 600.0,
      'Groceries': 500.0,
      'Bills & Utilities': 400.0,
      'Transport & Tolls': 300.0,
    };
  }

  Future<void> upsertBudget({
    required String category,
    required double monthlyLimit,
    String? month,
  }) async {
    try {
      await _dio.put(
        '/api/v1/budgets',
        data: {
          'category': category,
          'monthlyLimit': monthlyLimit,
          'month': month ?? currentMonth(),
        },
      );
    } catch (_) {
      // Optimistic local state handles offline/demo updates
    }
  }
}

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(apiClientProvider));
});
