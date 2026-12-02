enum BudgetStatus { onTrack, nearLimit, overBudget }

class CategoryBudget {
  const CategoryBudget({
    required this.id,
    required this.category,
    required this.month,
    required this.monthlyLimit,
    required this.spent,
  });

  final String id;
  final String category;
  final String month;
  final double monthlyLimit;
  final double spent;

  double get remaining => double.parse((monthlyLimit - spent).toStringAsFixed(2));
  double get percentUsed =>
      monthlyLimit > 0 ? double.parse(((spent / monthlyLimit) * 100).toStringAsFixed(1)) : 0;

  BudgetStatus get status {
    if (monthlyLimit > 0 && spent > monthlyLimit) return BudgetStatus.overBudget;
    if (percentUsed >= 80) return BudgetStatus.nearLimit;
    return BudgetStatus.onTrack;
  }

  CategoryBudget copyWith({double? monthlyLimit, double? spent}) {
    return CategoryBudget(
      id: id,
      category: category,
      month: month,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      spent: spent ?? this.spent,
    );
  }

  factory CategoryBudget.fromJson(Map<String, dynamic> json) {
    return CategoryBudget(
      id: json['id'] as String,
      category: json['category'] as String,
      month: json['month'] as String,
      monthlyLimit: (json['monthlyLimit'] as num).toDouble(),
      spent: ((json['spent'] ?? 0) as num).toDouble(),
    );
  }
}
