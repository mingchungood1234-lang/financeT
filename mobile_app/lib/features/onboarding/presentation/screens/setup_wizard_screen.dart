import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/native/notification_bridge.dart';
import '../../../../core/theme/app_theme.dart';
import '../providers/forwarding_status_provider.dart';

class SetupWizardScreen extends ConsumerStatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  ConsumerState<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends ConsumerState<SetupWizardScreen> {
  bool _notifAccessGranted = false;
  bool _batteryOptIgnored = false;
  bool _showDesktopSiteBanner = false;

  @override
  void initState() {
    super.initState();
    _checkAndroidPermissions();
  }

  Future<void> _checkAndroidPermissions() async {
    if (!Platform.isAndroid) return;
    final bridge = ref.read(notificationBridgeProvider);
    final granted = await bridge.isNotificationAccessGranted();
    final battery = await bridge.isBatteryOptimizationIgnored();
    if (mounted) {
      setState(() {
        _notifAccessGranted = granted;
        _batteryOptIgnored = battery;
      });
    }
  }

  Future<void> _openForwardingSettings({
    required String providerLabel,
    required String settingsUrl,
    required String alias,
    required String filterQuery,
  }) async {
    // Copy forwarding email alias to clipboard immediately
    await Clipboard.setData(ClipboardData(text: alias));
    setState(() => _showDesktopSiteBanner = true);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            'Copied $alias! Opening $providerLabel — tap "Request Desktop Website" in your browser to see Forwarding settings.',
          ),
          action: SnackBarAction(
            label: 'Copy Filter',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: filterQuery));
            },
          ),
        ),
      );
    }

    final uri = Uri.parse(settingsUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _launchBankApp(FinanceProvider provider) async {
    if (Platform.isAndroid) {
      final launched = await ref
          .read(notificationBridgeProvider)
          .launchAndroidApp(provider.androidPackage);
      if (launched) return;
      final storeUri = Uri.parse(
        'https://play.google.com/store/apps/details?id=${provider.androidPackage}',
      );
      await launchUrl(storeUri, mode: LaunchMode.externalApplication);
    } else {
      final uri = Uri.parse(provider.iosUrlScheme);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${provider.displayName} app is not installed on this device.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(forwardingStatusProvider);
    final theme = Theme.of(context);
    final isAndroid = Platform.isAndroid;

    final alias = statusAsync.valueOrNull?.inboundEmailAlias ?? 'u_8921@parse.yourdomain.com';
    final filterQuery =
        statusAsync.valueOrNull?.bankFilterQuery ?? ForwardingEndpoints.defaultBankFilterQuery;
    final verified = statusAsync.valueOrNull?.verified ?? false;
    final confirmationCode = statusAsync.valueOrNull?.confirmationCode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync & Setup Wizard'),
        actions: [
          IconButton(
            tooltip: 'Refresh Status',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.read(forwardingStatusProvider.notifier).refresh();
              _checkAndroidPermissions();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // 1. Live Email Forwarding Verification Status Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        verified ? Icons.verified_rounded : Icons.mark_email_unread_rounded,
                        color: verified ? AppTheme.inflowGreen : AppTheme.warningAmber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Auto-Forwarding Email Sync',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: (verified ? AppTheme.inflowGreen : AppTheme.warningAmber)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          verified ? 'Forwarding Connected' : 'Waiting for Gmail...',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: verified ? AppTheme.inflowGreen : AppTheme.warningAmber,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Request Desktop Website Reminder Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(
                          alpha: _showDesktopSiteBanner ? 0.6 : 0.2,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.desktop_windows_rounded,
                            size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mobile tip: When Gmail/Outlook opens in your browser, tap the browser menu and enable "Request Desktop Website" to reveal Forwarding settings.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Copyable Alias & Pre-Built Bank Filter Query
                  _CopyBox(
                    label: 'Your Unique Forwarding Email',
                    value: alias,
                    onCopied: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Forwarding email copied to clipboard')),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _CopyBox(
                    label: 'Pre-Built Bank Filter Query',
                    value: filterQuery,
                    onCopied: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Bank filter query copied to clipboard')),
                    ),
                  ),
                  if (confirmationCode != null) ...[
                    const SizedBox(height: 8),
                    _CopyBox(
                      label: 'Intercepted Gmail Confirmation Code',
                      value: confirmationCode,
                      onCopied: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Confirmation code copied')),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // 1-Tap Email Forwarding Navigator Buttons
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.mail_outline_rounded),
                      label: const Text('Open Gmail Forwarding Settings'),
                      onPressed: () => _openForwardingSettings(
                        providerLabel: 'Gmail',
                        settingsUrl: ForwardingEndpoints.gmailForwardingSettings,
                        alias: alias,
                        filterQuery: filterQuery,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openForwardingSettings(
                            providerLabel: 'Outlook',
                            settingsUrl: ForwardingEndpoints.outlookForwardingSettings,
                            alias: alias,
                            filterQuery: filterQuery,
                          ),
                          child: const Text('Outlook Settings'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openForwardingSettings(
                            providerLabel: 'iCloud Mail',
                            settingsUrl: ForwardingEndpoints.icloudMailSettings,
                            alias: alias,
                            filterQuery: filterQuery,
                          ),
                          child: const Text('iCloud Mail'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Android Real-Time Notification Access + Battery Optimization Card
          if (isAndroid) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Android Real-Time Listener',
                            style:
                                theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Icon(
                          _notifAccessGranted ? Icons.check_circle : Icons.error_outline,
                          color: _notifAccessGranted ? AppTheme.inflowGreen : AppTheme.warningAmber,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Captures TNG, CIMB OCTO, HLB Connect, and Wise alerts in real time. '
                      'Only those 4 package names are inspected; all other notifications are ignored.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        icon: const Icon(Icons.settings_applications_rounded),
                        label: Text(
                          _notifAccessGranted
                              ? 'Notification Access Enabled'
                              : 'Enable Notification Access',
                        ),
                        onPressed: () async {
                          await ref
                              .read(notificationBridgeProvider)
                              .openNotificationAccessSettings();
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.battery_saver_rounded),
                        label: Text(
                          _batteryOptIgnored
                              ? 'Battery Optimization Exempted'
                              : 'Disable Battery Optimization (Recommended)',
                        ),
                        onPressed: () async {
                          await ref
                              .read(notificationBridgeProvider)
                              .requestBatteryOptimizationExemption();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 3. iOS & Cross-Platform Reconciliation Dropzone
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.ios_share_rounded),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Monthly PDF / CSV Reconciliation',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Share TNG QR receipt screenshots or monthly PDF statements from TNG, HLB, CIMB, and Wise '
                    'via the Share Sheet, or upload directly below without creating duplicates.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('Open Statement Reconciliation Dropzone'),
                      onPressed: () => context.push('/statements'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. 1-Tap Bank / Wallet App Launchers
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1-Tap Bank & Wallet Launchers',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Open each app to verify your registered email address and push alert settings.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final provider in FinanceProvider.values)
                        ActionChip(
                          avatar: CircleAvatar(
                            backgroundColor: provider.brandColor,
                            radius: 10,
                          ),
                          label: Text('Open ${provider.displayName}'),
                          onPressed: () => _launchBankApp(provider),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyBox extends StatelessWidget {
  const _CopyBox({
    required this.label,
    required this.value,
    required this.onCopied,
  });

  final String label;
  final String value;
  final VoidCallback onCopied;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              onCopied();
            },
          ),
        ],
      ),
    );
  }
}
