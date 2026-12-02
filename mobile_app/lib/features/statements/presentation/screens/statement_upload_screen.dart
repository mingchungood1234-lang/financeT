import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../transactions/data/transaction_repository.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';

class StatementUploadScreen extends ConsumerStatefulWidget {
  const StatementUploadScreen({super.key});

  @override
  ConsumerState<StatementUploadScreen> createState() => _StatementUploadScreenState();
}

class _StatementUploadScreenState extends ConsumerState<StatementUploadScreen> {
  FinanceProvider _selectedProvider = FinanceProvider.tng;
  bool _uploading = false;
  Map<String, dynamic>? _lastResult;
  String? _error;

  Future<void> _pickAndUpload() async {
    setState(() {
      _error = null;
      _lastResult = null;
    });

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'csv'],
    );
    if (picked == null || picked.files.single.path == null) return;

    final file = picked.files.single;
    setState(() => _uploading = true);

    try {
      final result = await ref.read(transactionRepositoryProvider).uploadStatement(
            filePath: file.path!,
            filename: file.name,
            provider: _selectedProvider,
          );
      setState(() => _lastResult = result);
      ref.invalidate(transactionsProvider);
      ref.invalidate(monthlySummaryProvider);
    } catch (e) {
      setState(() => _error = 'Upload failed: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Statement Backfill')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Reconcile Monthly PDF or CSV Statements',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Backfill any unlogged TNG DuitNow QR scans or HLB in-app alerts. '
            'Existing transactions are automatically deduplicated via fingerprint hash.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in FinanceProvider.values)
                ChoiceChip(
                  label: Text(p.displayName),
                  selected: _selectedProvider == p,
                  onSelected: (_) => setState(() => _selectedProvider = p),
                ),
            ],
          ),
          const SizedBox(height: 20),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _uploading ? null : _pickAndUpload,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                color: theme.colorScheme.primary.withValues(alpha: 0.05),
              ),
              child: Column(
                children: [
                  if (_uploading)
                    const CircularProgressIndicator()
                  else
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 46,
                      color: theme.colorScheme.primary,
                    ),
                  const SizedBox(height: 12),
                  Text(
                    _uploading
                        ? 'Parsing & deduplicating statement...'
                        : 'Tap to select ${_selectedProvider.displayName} PDF / CSV',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tip: On iOS you can also tap Share directly from your bank app into FinanceT.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: AppTheme.outflowRed.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_error!, style: const TextStyle(color: AppTheme.outflowRed)),
              ),
            ),
          ],
          if (_lastResult != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppTheme.inflowGreen),
                        const SizedBox(width: 8),
                        Text(
                          'Reconciliation Complete',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('Parsed rows: ${_lastResult!['totalParsed'] ?? 0}'),
                    Text('New transactions added: ${_lastResult!['created'] ?? 0}'),
                    Text('Duplicates skipped: ${_lastResult!['duplicatesSkipped'] ?? 0}'),
                    Text('Paired internal transfers: ${_lastResult!['pairedInternalTransfers'] ?? 0}'),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
