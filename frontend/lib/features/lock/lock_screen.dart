import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'lock_provider.dart';
import '../../core/theme/app_colors.dart';
import '../auth/auth_provider.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final TextEditingController _mpinController = TextEditingController();
  String _errorText = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryBiometric();
    });
  }

  Future<void> _tryBiometric() async {
    final lockState = ref.read(lockProvider);
    if (lockState.isBiometricEnabled) {
      await ref.read(lockProvider.notifier).authenticateBiometric();
    }
  }

  void _submitMpin() {
    final mpin = _mpinController.text.trim();
    if (mpin.isEmpty) return;
    
    final success = ref.read(lockProvider.notifier).authenticateMpin(mpin);
    if (!success) {
      setState(() {
        _errorText = 'Incorrect MPIN';
        _mpinController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(lockProvider);
    
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 80,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 24),
                const Text(
                  'App Locked',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please authenticate to continue',
                  style: TextStyle(
                    color: AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 48),

                if (lockState.isBiometricEnabled)
                  ElevatedButton.icon(
                    onPressed: _tryBiometric,
                    icon: const Icon(Icons.fingerprint, size: 28),
                    label: const Text('Unlock with Fingerprint', style: TextStyle(fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                if (lockState.isBiometricEnabled && lockState.mpin != null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.0),
                    child: Text('OR', style: TextStyle(color: AppColors.textSecondaryLight, fontWeight: FontWeight.bold)),
                  ),

                if (lockState.mpin != null && lockState.mpin!.isNotEmpty) ...[
                  TextField(
                    controller: _mpinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    style: const TextStyle(letterSpacing: 24, fontSize: 24, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      hintText: '----',
                      counterText: '',
                      errorText: _errorText.isEmpty ? null : _errorText,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (val) {
                      if (val.length == 4) {
                        _submitMpin();
                      }
                      if (_errorText.isNotEmpty) {
                        setState(() => _errorText = '');
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _submitMpin,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      backgroundColor: AppColors.cardLight,
                      foregroundColor: AppColors.primary,
                    ),
                    child: const Text('Submit MPIN'),
                  ),
                ],

                const SizedBox(height: 32),
                TextButton(
                  onPressed: () {
                    // Reset lock state and sign out
                    ref.read(lockProvider.notifier).clearAll();
                    ref.read(authProvider.notifier).logout();
                  },
                  child: const Text(
                    'Forgot MPIN? Sign Out',
                    style: TextStyle(color: AppColors.pending),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
