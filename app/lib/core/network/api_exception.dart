import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details,
    this.isNetworkError = false,
  });

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? details;
  final bool isNetworkError;

  factory ApiException.fromDio(DioException err) {
    final response = err.response;
    final data = response?.data;
    if (data is Map<String, dynamic>) {
      final errorObj = data['error'];
      if (errorObj is Map<String, dynamic>) {
        final code = errorObj['code'] as String? ?? 'UNKNOWN_ERROR';
        final message =
            errorObj['message'] as String? ?? 'Permintaan gagal diproses.';
        final details = errorObj['details'] is Map<String, dynamic>
            ? errorObj['details'] as Map<String, dynamic>
            : null;
        return ApiException(
          code: code,
          message: message,
          statusCode: response?.statusCode,
          details: details,
        );
      }
    }

    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.connectionError) {
      return const ApiException(
        code: 'NETWORK_UNAVAILABLE',
        message:
            'Koneksi internet lemah atau terputus. Periksa sinyal Anda lalu coba lagi.',
        isNetworkError: true,
      );
    }

    return ApiException(
      code: 'HTTP_${response?.statusCode ?? 0}',
      message: 'Terjadi gangguan komunikasi dengan server.',
      statusCode: response?.statusCode,
    );
  }

  @override
  String toString() => 'ApiException($code: $message)';
}
