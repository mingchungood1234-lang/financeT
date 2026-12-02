import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/transaction_model.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onRecategorize,
  });

  final FinanceTransaction transaction;
  final ValueChanged<String> onRecategorize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeStr = DateFormat('HH:mm').format(transaction.occurredAt);
    final isInflow = transaction.direction == TransactionDirection.inflow;
    final isTransfer = transaction.direction == TransactionDirection.internalTransfer;

    final amountColor = isTransfer
        ? AppTheme.transferBlue
        : isInflow
            ? AppTheme.inflowGreen
            : theme.colorScheme.onSurface;
    final sign = isTransfer ? '⇄ ' : (isInflow ? '+' : '-');
    final myrFmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 2);

    return Dismissible(
      key: ValueKey('tx_${transaction.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        final chosen = await _showCategoryPicker(context, transaction.category);
        if (chosen != null) {
          onRecategorize(chosen);
        }
        return false; // Keep item in list after recategorizing
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.label_outline_rounded, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'Recategorize',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: CircleAvatar(
            backgroundColor: transaction.provider.brandColor.withValues(alpha: 0.14),
            child: Icon(
              AppCategories.iconFor(transaction.category),
              color: transaction.provider == FinanceProvider.wise
                  ? const Color(0xFF163300)
                  : transaction.provider.brandColor,
              size: 20,
            ),
          ),
          title: Text(
            transaction.merchantOrCounterparty,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: transaction.provider.brandColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    transaction.provider.apiCode,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: transaction.provider.foregroundColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${transaction.category} • $timeStr',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: transaction.category == 'Uncategorized'
                          ? AppTheme.warningAmber
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${myrFmt.format(transaction.myrEquivalent)}',
                style: AppTheme.tabularNumber(
                  theme.textTheme.titleSmall?.copyWith(
                    color: amountColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (transaction.currency != 'MYR')
                Text(
                  '${transaction.currency} ${transaction.amount.toStringAsFixed(2)}',
                  style: AppTheme.tabularNumber(
                    theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          onTap: () async {
            final chosen = await _showCategoryPicker(context, transaction.category);
            if (chosen != null) {
              onRecategorize(chosen);
            }
          },
        ),
      ),
    );
  }

  Future<String?> _showCategoryPicker(BuildContext context, String current) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                'Recategorize Transaction',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              for (final cat in AppCategories.all)
                ListTile(
                  leading: Icon(AppCategories.iconFor(cat)),
                  title: Text(cat),
                  trailing: cat == current ? const Icon(Icons.check_circle_rounded) : null,
                  onTap: () => Navigator.pop(ctx, cat),
                ),
            ],
          ),
        );
      },
    );
  }
}
