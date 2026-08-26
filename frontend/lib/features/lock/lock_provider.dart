import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';

final lockProvider = StateNotifierProvider<LockNotifier, AppLockState>((ref) {
  return LockNotifier();
});

class AppLockState {
  final bool isAppLocked;
  final bool isBiometricEnabled;
  final String? mpin;

  AppLockState({
    required this.isAppLocked,
    required this.isBiometricEnabled,
    this.mpin,
  });

  AppLockState copyWith({
    bool? isAppLocked,
    bool? isBiometricEnabled,
    String? mpin,
  }) {
    return AppLockState(
      isAppLocked: isAppLocked ?? this.isAppLocked,
      isBiometricEnabled: isBiometricEnabled ?? this.isBiometricEnabled,
      mpin: mpin ?? this.mpin,
    );
  }
}

class LockNotifier extends StateNotifier<AppLockState> {
  final LocalAuthentication _auth = LocalAuthentication();
  late SharedPreferences _prefs;

  LockNotifier() : super(AppLockState(isAppLocked: false, isBiometricEnabled: false)) {
    _init();
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    final bool isBiometricEnabled = _prefs.getBool('use_biometric') ?? false;
    final String? mpin = _prefs.getString('app_mpin');
    
    // If either is enabled, the app is locked upon startup
    final bool shouldLock = isBiometricEnabled || (mpin != null && mpin.isNotEmpty);

    state = state.copyWith(
      isAppLocked: shouldLock,
      isBiometricEnabled: isBiometricEnabled,
      mpin: mpin,
    );
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _prefs.setBool('use_biometric', enabled);
    state = state.copyWith(isBiometricEnabled: enabled);
  }

  Future<void> setMpin(String mpin) async {
    await _prefs.setString('app_mpin', mpin);
    state = state.copyWith(mpin: mpin);
  }

  Future<void> removeMpin() async {
    await _prefs.remove('app_mpin');
    state = state.copyWith(mpin: null);
  }

  Future<bool> authenticateBiometric() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      if (!canCheck || !isSupported) return false;

      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: 'Please authenticate to unlock the app',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );

      if (didAuthenticate) {
        unlockApp();
        return true;
      }
    } catch (e) {
      // Handle error
    }
    return false;
  }

  bool authenticateMpin(String enteredMpin) {
    if (state.mpin == enteredMpin) {
      unlockApp();
      return true;
    }
    return false;
  }

  void unlockApp() {
    state = state.copyWith(isAppLocked: false);
  }

  void lockApp() {
    // We only lock if they actually have a lock method enabled
    if (state.isBiometricEnabled || (state.mpin != null && state.mpin!.isNotEmpty)) {
      state = state.copyWith(isAppLocked: true);
    }
  }

  Future<void> clearAll() async {
    await _prefs.remove('use_biometric');
    await _prefs.remove('app_mpin');
    state = AppLockState(
      isAppLocked: false,
      isBiometricEnabled: false,
      mpin: null,
    );
  }
}
