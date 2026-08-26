import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Global callback that gets triggered when a 401 is received.
/// The app layer sets this to force-logout the user.
typedef OnUnauthorizedCallback = void Function();

class AuthInterceptor extends Interceptor {
  final _storage = const FlutterSecureStorage();

  /// Set this from the app layer to handle forced logout on 401.
  static OnUnauthorizedCallback? onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Read stored token — we MUST await this before continuing
    final token = await _storage.read(key: 'jwt_token');
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // If unauthorized (401), clear token and trigger app-level logout
    if (err.response?.statusCode == 401) {
      await _storage.delete(key: 'jwt_token');
      onUnauthorized?.call();
    }
    handler.next(err);
  }
}
