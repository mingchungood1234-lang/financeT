import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/transaction_model.dart';
import '../providers/transaction_providers.dart';

/// Unified Quick-Add (`Expense | Income | Transfer`) and Full Edit/Delete bottom sheet.
/// Updates both backend and local ledger state with instant balance recalculation.
class QuickAddTransactionSheet extends ConsumerStatefulWidget {
  const QuickAddTransactionSheet({super.key, this.existing});

  final FinanceTransaction? existing;

  static Future<void> show(BuildContext context, {FinanceTransaction? existing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => QuickAddTransactionSheet(existing: existing),
    );
  }

  @override
  ConsumerState<QuickAddTransactionSheet> createState() => _QuickAddTransactionSheetState();
}

class _QuickAddTransactionSheetState extends ConsumerState<QuickAddTransactionSheet> {
  late TransactionDirection _direction;
  late FinanceProvider _provider;
  FinanceProvider _toProvider = FinanceProvider.tng;
  late String _currency;
  late String _category;
  late DateTime _occurredAt;

  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;
  late final TextEditingController _refController;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final tx = widget.existing;
    _direction = tx?.direction ?? TransactionDirection.outflow;
    _provider = tx?.provider ?? FinanceProvider.tng;
    _toProvider = _provider == FinanceProvider.tng ? FinanceProvider.cimb : FinanceProvider.tng;
    _currency = tx?.currency ?? 'MYR';
    _category = tx?.category ?? 'Food & Dining';
    _occurredAt = tx?.occurredAt ?? DateTime.now();

    _amountController = TextEditingController(
      text: tx != null ? tx.amount.toStringAsFixed(2) : '',
    );
    _merchantController = TextEditingController(text: tx?.merchantOrCounterparty ?? '');
    _refController = TextEditingController(text: tx?.referenceNo ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _refController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.trim().replaceAll(',', ''));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid positive amount.')),
      );
      return;
    }

    final merchant = _merchantController.text.trim().isNotEmpty
        ? _merchantController.text.trim()
        : (_direction == TransactionDirection.internalTransfer
            ? 'Transfer to ${_toProvider.displayName}'
            : '${_provider.displayName} Entry');

    setState(() => _saving = true);

    try {
      final notifier = ref.read(ledgerProvider.notifier);
      if (_isEditing) {
        final updated = widget.existing!.copyWith(
          provider: _provider,
          direction: _direction,
          amount: amount,
          currency: _currency,
          merchantOrCounterparty: merchant,
          category: _direction == TransactionDirection.internalTransfer
              ? 'Wallet Reload / Transfer'
              : _category,
          occurredAt: _occurredAt,
          referenceNo: _refController.text.trim().isEmpty ? null : _refController.text.trim(),
        );
        await notifier.updateEntry(updated);
      } else {
        await notifier.addManual(
          provider: _provider,
          toProvider: _direction == TransactionDirection.internalTransfer ? _toProvider : null,
          direction: _direction,
          amount: amount,
          currency: _currency,
          merchantOrCounterparty: merchant,
          category: _direction == TransactionDirection.internalTransfer
              ? 'Wallet Reload / Transfer'
              : _category,
          occurredAt: _occurredAt,
          referenceNo: _refController.text.trim().isEmpty ? null : _refController.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final tx = widget.existing;
    if (tx == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Transaction?'),
        content: Text(
          'Remove "${tx.merchantOrCounterparty}" and automatically recalculate your ${tx.provider.displayName} balance?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.outflowRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(ledgerProvider.notifier).deleteEntry(tx.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isEditing ? 'Edit Transaction' : 'Quick Add Transaction',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: 'Delete Transaction',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.outflowRed),
                    onPressed: _saving ? null : _delete,
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Segmented Control: Expense | Income | Transfer
            SegmentedButton<TransactionDirection>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: TransactionDirection.outflow,
                  label: Text('Expense'),
                  icon: Icon(Icons.north_east_rounded, size: 16),
                ),
                ButtonSegment(
                  value: TransactionDirection.inflow,
                  label: Text('Income'),
                  icon: Icon(Icons.south_west_rounded, size: 16),
                ),
                ButtonSegment(
                  value: TransactionDirection.internalTransfer,
                  label: Text('Transfer'),
                  icon: Icon(Icons.swap_horiz_rounded, size: 16),
                ),
              ],
              selected: {_direction},
              onSelectionChanged: (selection) {
                setState(() {
                  _direction = selection.first;
                  if (_direction == TransactionDirection.inflow && _category == 'Food & Dining') {
                    _category = 'Salary & Income';
                  } else if (_direction == TransactionDirection.internalTransfer) {
                    _category = 'Wallet Reload / Transfer';
                  }
                });
              },
            ),
            const SizedBox(height: 14),

            // Amount + Currency Row
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: AppTheme.tabularNumber(
                      theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      hintText: '0.00',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: const InputDecoration(labelText: 'Currency'),
                    items: const [
                      DropdownMenuItem(value: 'MYR', child: Text('MYR')),
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'SGD', child: Text('SGD')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _currency = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Account Selection (Source + Optional Destination for Transfers)
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<FinanceProvider>(
                    value: _provider,
                    decoration: InputDecoration(
                      labelText: _direction == TransactionDirection.internalTransfer
                          ? 'From Account'
                          : 'Account',
                    ),
                    items: [
                      for (final p in FinanceProvider.values)
                        DropdownMenuItem(value: p, child: Text(p.displayName)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _provider = v);
                    },
                  ),
                ),
                if (_direction == TransactionDirection.internalTransfer && !_isEditing) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<FinanceProvider>(
                      value: _toProvider,
                      decoration: const InputDecoration(labelText: 'To Account'),
                      items: [
                        for (final p in FinanceProvider.values)
                          DropdownMenuItem(value: p, child: Text(p.displayName)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _toProvider = v);
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _merchantController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _direction == TransactionDirection.internalTransfer
                    ? 'Transfer Note'
                    : 'Merchant or Counterparty',
                hintText: _direction == TransactionDirection.internalTransfer
                    ? 'e.g. TNG eWallet Reload'
                    : 'e.g. Zus Coffee, Jaya Grocer',
              ),
            ),
            const SizedBox(height: 12),

            if (_direction != TransactionDirection.internalTransfer) ...[
              DropdownButtonFormField<String>(
                value: AppCategories.all.contains(_category) ? _category : 'Uncategorized',
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final cat in AppCategories.all)
                    DropdownMenuItem(value: cat, child: Text(cat)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
            ],

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(DateFormat('d MMM yyyy, HH:mm').format(_occurredAt)),
                    onPressed: () async {
                      final pickedDate = await showDatePicker(
                        context: context,
                        initialDate: _occurredAt,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (pickedDate != null) {
                        setState(() {
                          _occurredAt = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            _occurredAt.hour,
                            _occurredAt.minute,
                          );
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : (_isEditing ? 'Save Changes & Recalculate Balance' : 'Add Transaction'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
