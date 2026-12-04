import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/token_storage_service.dart';
import 'api_error_handler.dart';
import 'auth_interceptor.dart';

/// عميل الشبكة الرئيسي المبني على Dio مع BaseOptions و Interceptors ومعالجة الأخطاء.
class DioClient {
  DioClient({
    required TokenStorageService tokenStorage,
    VoidCallback? onSessionExpired,
    String baseUrl = defaultBaseUrl,
  }) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // إضافة معترض المصادقة وتجديد التوكن
    _dio.interceptors.add(
      AuthInterceptor(
        tokenStorage: tokenStorage,
        baseUrl: baseUrl,
        onSessionExpired: onSessionExpired,
      ),
    );

    // إضافة LogInterceptor لمراقبة الطلبات والاستجابات أثناء التطوير
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: true,
          requestBody: true,
          responseHeader: false,
          responseBody: true,
          error: true,
        ),
      );
    }
  }

  static const String defaultBaseUrl = 'http://testapi13.runasp.net';

  late final Dio _dio;

  /// إتاحة كائن Dio لمن يحتاجه في الاختبارات أو المستودعات
  Dio get dio => _dio;

  /// تنفيذ طلب GET مع معالجة موحدة للأخطاء عبر ApiErrorHandler
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  /// تنفيذ طلب POST مع معالجة موحدة للأخطاء عبر ApiErrorHandler
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  /// تنفيذ طلب PUT مع معالجة موحدة للأخطاء عبر ApiErrorHandler
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  /// تنفيذ طلب DELETE مع معالجة موحدة للأخطاء عبر ApiErrorHandler
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }
}
