import '../../../core/constants/providers.dart';

enum TransactionDirection {
  inflow('INFLOW'),
  outflow('OUTFLOW'),
  internalTransfer('INTERNAL_TRANSFER');

  const TransactionDirection(this.apiValue);
  final String apiValue;

  static TransactionDirection fromApi(String value) {
    return TransactionDirection.values.firstWhere(
      (d) => d.apiValue == value.toUpperCase(),
      orElse: () => TransactionDirection.outflow,
    );
  }
}

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.provider,
    required this.direction,
    required this.amount,
    required this.currency,
    required this.myrEquivalent,
    required this.merchantOrCounterparty,
    required this.category,
    required this.sourceChannel,
    required this.occurredAt,
    this.referenceNo,
    this.pairedTransactionId,
  });

  final String id;
  final FinanceProvider provider;
  final TransactionDirection direction;
  final double amount;
  final String currency;
  final double myrEquivalent;
  final String merchantOrCounterparty;
  final String category;
  final String sourceChannel;
  final DateTime occurredAt;
  final String? referenceNo;
  final String? pairedTransactionId;

  FinanceTransaction copyWith({
    String? category,
    String? merchantOrCounterparty,
    TransactionDirection? direction,
  }) {
    return FinanceTransaction(
      id: id,
      provider: provider,
      direction: direction ?? this.direction,
      amount: amount,
      currency: currency,
      myrEquivalent: myrEquivalent,
      merchantOrCounterparty: merchantOrCounterparty ?? this.merchantOrCounterparty,
      category: category ?? this.category,
      sourceChannel: sourceChannel,
      occurredAt: occurredAt,
      referenceNo: referenceNo,
      pairedTransactionId: pairedTransactionId,
    );
  }

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    return FinanceTransaction(
      id: json['id'] as String,
      provider: FinanceProvider.fromCode(json['provider'] as String),
      direction: TransactionDirection.fromApi(json['direction'] as String),
      amount: (json['amount'] as num).toDouble(),
      currency: (json['currency'] as String?) ?? 'MYR',
      myrEquivalent: (json['myrEquivalent'] as num).toDouble(),
      merchantOrCounterparty: json['merchantOrCounterparty'] as String,
      category: (json['category'] as String?) ?? 'Uncategorized',
      sourceChannel: (json['sourceChannel'] as String?) ?? 'ANDROID_PUSH',
      occurredAt: DateTime.parse(json['occurredAt'] as String),
      referenceNo: json['referenceNo'] as String?,
      pairedTransactionId: json['pairedTransactionId'] as String?,
    );
  }
}

class CategorySlice {
  const CategorySlice({
    required this.category,
    required this.amount,
    required this.percentage,
  });

  final String category;
  final double amount;
  final double percentage;

  factory CategorySlice.fromJson(Map<String, dynamic> json) {
    return CategorySlice(
      category: json['category'] as String,
      amount: (json['amount'] as num).toDouble(),
      percentage: (json['percentage'] as num).toDouble(),
    );
  }
}

class DailyCashFlowPoint {
  const DailyCashFlowPoint({
    required this.date,
    required this.inflow,
    required this.outflow,
  });

  final String date;
  final double inflow;
  final double outflow;

  factory DailyCashFlowPoint.fromJson(Map<String, dynamic> json) {
    return DailyCashFlowPoint(
      date: json['date'] as String,
      inflow: (json['inflow'] as num).toDouble(),
      outflow: (json['outflow'] as num).toDouble(),
    );
  }
}

class MonthlyCashFlowSummary {
  const MonthlyCashFlowSummary({
    required this.month,
    required this.totalInflow,
    required this.totalOutflow,
    required this.netCashFlow,
    required this.internalTransferVolume,
    required this.uncategorizedCount,
    required this.categoryBreakdown,
    required this.dailyTrend,
  });

  final String month;
  final double totalInflow;
  final double totalOutflow;
  final double netCashFlow;
  final double internalTransferVolume;
  final int uncategorizedCount;
  final List<CategorySlice> categoryBreakdown;
  final List<DailyCashFlowPoint> dailyTrend;

  factory MonthlyCashFlowSummary.fromJson(Map<String, dynamic> json) {
    return MonthlyCashFlowSummary(
      month: json['month'] as String,
      totalInflow: (json['totalInflow'] as num).toDouble(),
      totalOutflow: (json['totalOutflow'] as num).toDouble(),
      netCashFlow: (json['netCashFlow'] as num).toDouble(),
      internalTransferVolume: (json['internalTransferVolume'] as num).toDouble(),
      uncategorizedCount: (json['uncategorizedCount'] as num).toInt(),
      categoryBreakdown: (json['categoryBreakdown'] as List<dynamic>)
          .map((e) => CategorySlice.fromJson(e as Map<String, dynamic>))
          .toList(),
      dailyTrend: (json['dailyTrend'] as List<dynamic>)
          .map((e) => DailyCashFlowPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
