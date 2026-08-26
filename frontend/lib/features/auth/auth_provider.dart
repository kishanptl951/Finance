import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../../core/network/auth_interceptor.dart';
import '../dashboard/dashboard_provider.dart';
import '../loans/borrower_provider.dart';
import '../fds/fd_provider.dart';

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final String? errorMessage;
  final String? email;

  AuthState({
    required this.isAuthenticated,
    required this.isLoading,
    this.errorMessage,
    this.email,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    String? errorMessage,
    String? email,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      email: email ?? this.email,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final _storage = const FlutterSecureStorage();
  final _api = ApiClient().dio;
  final Ref ref;

  AuthNotifier(this.ref) : super(AuthState(isAuthenticated: false, isLoading: true)) {
    _init();
  }

  void _init() {
    // Register the 401 callback so expired tokens force a logout
    AuthInterceptor.onUnauthorized = _forceLogout;
    _checkToken();
  }

  /// Called by the AuthInterceptor when a 401 is received
  void _forceLogout() {
    if (state.isAuthenticated) {
      state = AuthState(isAuthenticated: false, isLoading: false,
          errorMessage: 'Session expired. Please login again.');
    }
  }

  Future<void> _checkToken() async {
    final token = await _storage.read(key: 'jwt_token');
    if (token != null) {
      // Validate that the stored token is still accepted by the server
      try {
        await _api.get('/dashboard/',
            options: Options(headers: {'Authorization': 'Bearer $token'}));
        state = AuthState(isAuthenticated: true, isLoading: false);
      } catch (e) {
        // Token is expired or invalid — clear it
        await _storage.delete(key: 'jwt_token');
        state = AuthState(isAuthenticated: false, isLoading: false);
      }
    } else {
      state = AuthState(isAuthenticated: false, isLoading: false);
    }
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final response = await _api.post('/auth/login', data: {
        'username': email, // OAuth2 Password form expects username
        'password': password,
      }, options: Options(contentType: Headers.formUrlEncodedContentType));

      final token = response.data['access_token'];
      await _storage.write(key: 'jwt_token', value: token);

      // Invalidate data providers so they re-fetch with the new token
      _invalidateDataProviders();

      state = AuthState(isAuthenticated: true, isLoading: false, email: email);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Login failed. Please check credentials.',
      );
    }
  }

  Future<void> register(String email, String password, String name) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _api.post('/auth/register', data: {
        'email': email,
        'password': password,
        'full_name': name,
      });

      // Automatically login after successful registration
      await login(email, password);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Registration failed. Email might already exist.',
      );
    }
  }

  Future<void> logout() async {
    await _storage.delete(key: 'jwt_token');
    // Invalidate all data providers so stale data is cleared
    _invalidateDataProviders();
    state = AuthState(isAuthenticated: false, isLoading: false);
  }

  /// Returns null on success, or an error message string on failure.
  Future<String?> sendForgotPasswordOtp(String email) async {
    try {
      await _api.post('/auth/forgot-password', data: {'email': email});
      return null;
    } catch (e) {
      return 'Failed to send OTP. Please try again.';
    }
  }

  /// Returns null on success, or an error message string on failure.
  Future<String?> resetPassword(String email, String otp, String newPassword) async {
    try {
      await _api.post('/auth/reset-password', data: {
        'email': email,
        'otp': otp,
        'new_password': newPassword,
      });
      return null;
    } catch (e) {
      if (e is DioException && e.response != null) {
        return e.response?.data['detail'] ?? 'Invalid OTP or expired';
      }
      return 'Failed to reset password. Please try again.';
    }
  }

  /// Invalidate dashboard, borrowers, and FD providers to force a fresh fetch
  void _invalidateDataProviders() {
    // Using dynamic imports to avoid circular dependency
    // We invalidate by reading and re-fetching from the providers
    try {
      // We'll trigger re-creation of providers through container invalidation
      ref.invalidate(_dashboardProviderKey);
      ref.invalidate(_borrowersProviderKey);
      ref.invalidate(_fdsProviderKey);
    } catch (_) {
      // Providers might not exist yet on first login — that's fine
    }
  }
}

// Provider keys for invalidation

final _dashboardProviderKey = dashboardProvider;
final _borrowersProviderKey = borrowersProvider;
final _fdsProviderKey = fdsProvider;

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});
