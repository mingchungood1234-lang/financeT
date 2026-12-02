import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/budget_model.dart';
import '../providers/budget_providers.dart';

class BudgetOverviewCard extends ConsumerWidget {
  const BudgetOverviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgets = ref.watch(monthlyBudgetsProvider);
    final theme = Theme.of(context);
    final myrFmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Category Budgets',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tracks manual & auto-captured outflows',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.secondaryText),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _openBudgetEditor(context, ref),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Set Limit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (budgets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No category budgets set yet. Tap "Set Limit" to create one.',
                  style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.secondaryText),
                ),
              )
            else
              for (final b in budgets) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openBudgetEditor(
                    context,
                    ref,
                    initialCategory: b.category,
                    initialLimit: b.monthlyLimit,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _BudgetProgressRow(budget: b, formatter: myrFmt),
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _openBudgetEditor(
    BuildContext context,
    WidgetRef ref, {
    String? initialCategory,
    double? initialLimit,
  }) async {
    String selectedCategory = initialCategory ?? AppCategories.budgetable.first;
    final limitController = TextEditingController(
      text: initialLimit != null ? initialLimit.toStringAsFixed(0) : '500',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Set Monthly Category Budget',
                    style: Theme.of(ctx)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final cat in AppCategories.budgetable)
                        DropdownMenuItem(value: cat, child: Text(cat)),
                    ],
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedCategory = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: limitController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monthly Limit (MYR)',
                      prefixText: 'RM ',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final parsed = double.tryParse(limitController.text.trim());
                        if (parsed == null || parsed <= 0) return;
                        await ref
                            .read(budgetLimitsProvider.notifier)
                            .setBudget(selectedCategory, parsed);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Save Budget'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _BudgetProgressRow extends StatelessWidget {
  const _BudgetProgressRow({required this.budget, required this.formatter});

  final CategoryBudget budget;
  final NumberFormat formatter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color barColor;
    final Color badgeBg;
    final String statusLabel;

    switch (budget.status) {
      case BudgetStatus.overBudget:
        barColor = AppTheme.outflowRed;
        badgeBg = AppTheme.outflowBg;
        statusLabel = 'Over';
        break;
      case BudgetStatus.nearLimit:
        barColor = AppTheme.warningAmber;
        badgeBg = AppTheme.warningBg;
        statusLabel = '${budget.percentUsed.toStringAsFixed(0)}%';
        break;
      case BudgetStatus.onTrack:
        barColor = AppTheme.calmTeal;
        badgeBg = AppTheme.calmTealSoft;
        statusLabel = '${budget.percentUsed.toStringAsFixed(0)}%';
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(AppCategories.iconFor(budget.category), size: 17, color: AppTheme.deepNavy),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                budget.category,
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${formatter.format(budget.spent)} / ${formatter.format(budget.monthlyLimit)}',
              style: AppTheme.tabularNumber(
                theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                statusLabel,
                style: AppTheme.tabularNumber(
                  theme.textTheme.labelSmall?.copyWith(
                    color: barColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (budget.percentUsed / 100).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: AppTheme.borderColor,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
