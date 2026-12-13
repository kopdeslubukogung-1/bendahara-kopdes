import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../security/secure_token_storage.dart';
import 'api_exception.dart';

typedef SessionExpiredCallback = Future<void> Function();

class ApiClient {
  ApiClient({
    required this.tokenStorage,
    required this.onSessionExpired,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 25),
                sendTimeout: const Duration(seconds: 20),
                headers: <String, dynamic>{
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                  'X-Platform': AppConfig.platformHeader,
                  'X-Device-Name': kIsWeb ? 'Web Browser' : 'Android Device',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _handleRequest,
        onError: _handleError,
      ),
    );
  }

  final SecureTokenStorage tokenStorage;
  final SessionExpiredCallback onSessionExpired;
  final Dio _dio;
  final Uuid _uuid = const Uuid();

  Completer<bool>? _refreshCompleter;

  String newIdempotencyKey() => _uuid.v4();

  Future<void> _handleRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final skipAuth = options.extra['skipAuth'] == true;
    if (!skipAuth) {
      try {
        final tokens = await tokenStorage.readTokens();
        if (tokens != null) {
          options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
        }
      } catch (_) {
        // Proceed without token so server returns clean 401 AUTH_TOKEN_INVALID
      }
    }
    handler.next(options);
  }

  Future<void> _handleError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final alreadyRetried = err.requestOptions.extra['_retried'] == true;
    final skipAuth = err.requestOptions.extra['skipAuth'] == true;

    String? errorCode;
    if (response?.data is Map<String, dynamic>) {
      final errorMap = (response!.data as Map<String, dynamic>)['error'];
      if (errorMap is Map<String, dynamic>) {
        errorCode = errorMap['code'] as String?;
      }
    }

    if (response?.statusCode == 401 &&
        !alreadyRetried &&
        !skipAuth &&
        errorCode == 'AUTH_TOKEN_EXPIRED') {
      final refreshed = await _tryRefreshTokens();
      if (refreshed) {
        final tokens = await tokenStorage.readTokens();
        if (tokens != null) {
          final opts = err.requestOptions;
          opts.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
          opts.extra['_retried'] = true;
          try {
            final retryResponse = await _dio.fetch<dynamic>(opts);
            handler.resolve(retryResponse);
            return;
          } on DioException catch (retryErr) {
            handler.next(retryErr);
            return;
          }
        }
      }
      await onSessionExpired();
    } else if (response?.statusCode == 401 &&
        !skipAuth &&
        errorCode == 'AUTH_TOKEN_INVALID') {
      await onSessionExpired();
    }

    handler.next(err);
  }

  Future<bool> _tryRefreshTokens() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final current = await tokenStorage.readTokens();
      if (current == null) {
        completer.complete(false);
        return false;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 25),
          headers: <String, dynamic>{
            'Content-Type': 'application/json',
            'X-Platform': AppConfig.platformHeader,
          },
        ),
      );

      final res = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': current.refreshToken},
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      final nextAccess = data?['accessToken'] as String?;
      final nextRefresh = data?['refreshToken'] as String?;

      if (nextAccess == null || nextRefresh == null) {
        completer.complete(false);
        return false;
      }

      await tokenStorage.saveTokens(
        StoredTokens(accessToken: nextAccess, refreshToken: nextRefresh),
      );
      completer.complete(true);
      return true;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
        options: Options(extra: {'skipAuth': skipAuth}),
      );
      return _unwrap(res.data);
    } on DioException catch (err) {
      throw ApiException.fromDio(err);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
    String? transactionPin,
    String? idempotencyKey,
    bool skipAuth = false,
  }) async {
    try {
      final headers = <String, dynamic>{};
      if (transactionPin != null) headers['X-Transaction-Pin'] = transactionPin;
      if (idempotencyKey != null) headers['X-Idempotency-Key'] = idempotencyKey;

      final res = await _dio.post<Map<String, dynamic>>(
        path,
        data: data ?? const <String, dynamic>{},
        options: Options(
          headers: headers.isEmpty ? null : headers,
          extra: {'skipAuth': skipAuth},
        ),
      );
      return _unwrap(res.data);
    } on DioException catch (err) {
      throw ApiException.fromDio(err);
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? data,
    String? transactionPin,
  }) async {
    try {
      final headers = transactionPin != null
          ? <String, dynamic>{'X-Transaction-Pin': transactionPin}
          : null;
      final res = await _dio.patch<Map<String, dynamic>>(
        path,
        data: data ?? const <String, dynamic>{},
        options: Options(headers: headers),
      );
      return _unwrap(res.data);
    } on DioException catch (err) {
      throw ApiException.fromDio(err);
    }
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    String? transactionPin,
  }) async {
    try {
      final headers = transactionPin != null
          ? <String, dynamic>{'X-Transaction-Pin': transactionPin}
          : null;
      final res = await _dio.delete<Map<String, dynamic>>(
        path,
        options: Options(headers: headers),
      );
      return _unwrap(res.data);
    } on DioException catch (err) {
      throw ApiException.fromDio(err);
    }
  }

  Map<String, dynamic> _unwrap(Map<String, dynamic>? body) {
    if (body == null || body['ok'] != true) {
      throw const ApiException(
        code: 'INVALID_RESPONSE',
        message: 'Format respons server tidak dikenali.',
      );
    }
    return body;
  }
}
