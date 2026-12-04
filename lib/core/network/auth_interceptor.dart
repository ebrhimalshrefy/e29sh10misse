import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/token_storage_service.dart';

/// معترض المصادقة المسؤول عن:
/// 1. إضافة `Authorization: Bearer <accessToken>` تلقائياً للطلبات المحمية.
/// 2. التقاط استجابة 401 للطلبات المحمية ومحاولة تجديد التوكن عبر `/refresh`.
/// 3. إعادة إرسال الطلب الأصلي بعد نجاح تجديد التوكن.
/// 4. تنفيذ رد الفعل عند فشل التجديد (مسح الجلسة وإعادة التوجيه لشاشة الدخول).
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._tokenStorage,
    required String baseUrl,
    this._onSessionExpired,
  }) : _refreshDio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        );

  final TokenStorageService _tokenStorage;
  final VoidCallback? _onSessionExpired;
  final Dio _refreshDio;

  /// المسارات التي لا تحتاج لإضافة التوكن ولا يجب تفعيل Refresh Token عند فشلها
  static const List<String> _publicAuthPaths = [
    '/login',
    '/register',
    '/refresh',
  ];

  bool _isPublicAuthRequest(String path) {
    final normalized = path.toLowerCase();
    return _publicAuthPaths.any((p) => normalized.endsWith(p));
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!_isPublicAuthRequest(options.path)) {
      final token = _tokenStorage.accessToken;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;

    // تجاهل 401 إذا كانت من مسارات المصادقة العامة أو إذا تمت محاولة إعادة الإرسال مسبقاً
    if (statusCode != 401 ||
        _isPublicAuthRequest(requestOptions.path) ||
        requestOptions.extra['_retried'] == true) {
      handler.next(err);
      return;
    }

    final currentRefreshToken = _tokenStorage.refreshToken;
    if (currentRefreshToken == null || currentRefreshToken.isEmpty) {
      await _handleRefreshFailure();
      handler.next(err);
      return;
    }

    try {
      // استدعاء نقطة النهاية POST /refresh بالصيغة المعتمدة في Swagger: {"refreshToken": "..."}
      final refreshResponse = await _refreshDio.post<Map<String, dynamic>>(
        '/refresh',
        data: {'refreshToken': currentRefreshToken},
      );

      final responseData = refreshResponse.data;
      final newAccessToken = responseData?['accessToken']?.toString();
      final newRefreshToken = responseData?['refreshToken']?.toString();

      if (refreshResponse.statusCode == 200 &&
          newAccessToken != null &&
          newAccessToken.isNotEmpty) {
        await _tokenStorage.saveSession(
          accessToken: newAccessToken,
          refreshToken: (newRefreshToken != null && newRefreshToken.isNotEmpty)
              ? newRefreshToken
              : currentRefreshToken,
        );

        // تحديث ترويسة الطلب الأصلي وإعادة تنفيذه بالتوكن الجديد
        requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
        requestOptions.extra['_retried'] = true;

        final retryResponse = await _refreshDio.fetch<dynamic>(requestOptions);
        handler.resolve(retryResponse);
        return;
      }

      await _handleRefreshFailure();
      handler.next(err);
    } on DioException catch (_) {
      await _handleRefreshFailure();
      handler.next(err);
    } catch (_) {
      await _handleRefreshFailure();
      handler.next(err);
    }
  }

  Future<void> _handleRefreshFailure() async {
    await _tokenStorage.clearAll();
    _onSessionExpired?.call();
  }
}
