import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../loans/borrower_provider.dart';
import '../fds/fd_provider.dart';
import '../dashboard/dashboard_provider.dart';
import '../../core/utils/pdf_generator.dart';
import '../../core/utils/excel_generator.dart';
import '../lock/lock_provider.dart';
import 'dart:math';

// Simple theme provider to allow settings screen to toggle between light/dark modes
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isOperating = false;

  void _exportToExcel() async {
    setState(() => _isOperating = true);
    try {
      final borrowers = ref.read(borrowersProvider).value ?? [];
      final fds = ref.read(fdsProvider).value ?? [];
      
      await ExcelGenerator.exportData(borrowers, fds);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Excel file downloaded successfully!', style: TextStyle(color: Colors.white)), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export to Excel: $e'), backgroundColor: AppColors.pending),
        );
      }
    } finally {
      if (mounted) setState(() => _isOperating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentTheme = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Profile Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.person, size: 36, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Finance Agent Profile',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ref.read(authProvider).email ?? 'agent@finance.com',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // General Settings
          const Text('Preference', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Enable premium dark theme layout'),
                  value: currentTheme == ThemeMode.dark,
                  secondary: const Icon(Icons.dark_mode_outlined),
                  onChanged: (bool value) {
                    ref.read(themeModeProvider.notifier).state =
                        value ? ThemeMode.dark : ThemeMode.light;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Security Settings
          const Text('Security', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Consumer(
              builder: (context, ref, _) {
                final lockState = ref.watch(lockProvider);
                return Column(
                  children: [
                    SwitchListTile(
                      title: const Text('App Lock (Fingerprint)'),
                      subtitle: const Text('Require authentication to open app'),
                      value: lockState.isBiometricEnabled,
                      secondary: const Icon(Icons.fingerprint),
                      onChanged: (bool value) {
                        ref.read(lockProvider.notifier).setBiometricEnabled(value);
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.pin, color: AppColors.primary),
                      title: Text(lockState.mpin != null && lockState.mpin!.isNotEmpty ? 'Change MPIN' : 'Set MPIN'),
                      subtitle: const Text('Use a 4-digit PIN as fallback'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        _showMpinSetupDialog(context, ref);
                      },
                    ),
                    if (lockState.mpin != null && lockState.mpin!.isNotEmpty) ...[
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.delete_outline, color: AppColors.pending),
                        title: const Text('Remove MPIN'),
                        onTap: () {
                          ref.read(lockProvider.notifier).removeMpin();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('MPIN removed')),
                          );
                        },
                      ),
                    ]
                  ],
                );
              }
            ),
          ),
          const SizedBox(height: 24),
          // Reports Generation
          const Text('Reports', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf, color: AppColors.primary),
                  title: const Text('Overall Loan Portfolio Report'),
                  subtitle: const Text('Generate a complete PDF report of all lent money'),
                  trailing: const Icon(Icons.download),
                  onTap: () {
                     final borrowersState = ref.read(borrowersProvider);
                     borrowersState.whenData((borrowers) {
                         PdfGenerator.generateOverallLoanReport(borrowers, ref.read(authProvider).email ?? 'Agent');
                     });
                  },
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf, color: AppColors.primaryLight),
                  title: const Text('Overall FDs Report'),
                  subtitle: const Text('Generate a complete PDF report of all Fixed Deposits'),
                  trailing: const Icon(Icons.download),
                  onTap: () {
                     final fdsState = ref.read(fdsProvider);
                     fdsState.whenData((fds) {
                         PdfGenerator.generateOverallFDReport(fds, ref.read(authProvider).email ?? 'Agent');
                     });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Data Backup
          const Text('Data Backup & Recovery', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.table_view, color: AppColors.primaryLight),
                  title: const Text('Export Data to Excel'),
                  subtitle: const Text('Download a complete spreadsheet of all loans and FDs'),
                  trailing: _isOperating ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download),
                  onTap: _isOperating ? null : _exportToExcel,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          // Logout
          ElevatedButton.icon(
            onPressed: () {
              ref.read(authProvider.notifier).logout();
              ref.invalidate(borrowersProvider);
              ref.invalidate(fdsProvider);
              ref.invalidate(dashboardProvider);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pending,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMpinSetupDialog(BuildContext context, WidgetRef ref) {
    final mpinController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set MPIN'),
        content: TextField(
          controller: mpinController,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Enter 4-digit MPIN',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final mpin = mpinController.text.trim();
              if (mpin.length == 4) {
                ref.read(lockProvider.notifier).setMpin(mpin);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('MPIN successfully set')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
