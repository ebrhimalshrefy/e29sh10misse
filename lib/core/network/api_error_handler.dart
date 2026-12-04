import 'dart:io';
import 'package:dio/dio.dart';

/// استثناء موحد لأخطاء الـ API يحتوي على رسالة واضحة باللغة العربية ورمز الحالة.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errors = const [],
    this.isUnauthorized = false,
  });

  final String message;
  final int? statusCode;
  final List<String> errors;
  final bool isUnauthorized;

  @override
  String toString() => message;
}

/// معالج أخطاء الشبكة واستجابات ASP.NET Core (ProblemDetails / ValidationProblemDetails).
class ApiErrorHandler {
  ApiErrorHandler._();

  /// تحويل أي خطأ (خصوصاً DioException) إلى ApiException مفهوم للمستخدم.
  static ApiException handle(dynamic error) {
    if (error is ApiException) {
      return error;
    }

    if (error is DioException) {
      return _handleDioException(error);
    }

    if (error is SocketException) {
      return const ApiException(
        message: 'لا يوجد اتصال بالإنترنت. يرجى التحقق من الشبكة والمحاولة مرة أخرى.',
      );
    }

    return const ApiException(
      message: 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
    );
  }

  /// استخراج رسالة الخطأ مباشرة كـ String.
  static String getErrorMessage(dynamic error) {
    return handle(error).message;
  }

  static ApiException _handleDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
        return const ApiException(
          message: 'انتهت مهلة الاتصال بالخادم. يرجى التحقق من سرعة الإنترنت والمحاولة مجدداً.',
        );

      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message: 'استغرق الخادم وقتاً طويلاً للرد. يرجى المحاولة مرة أخرى.',
        );

      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'تعذر الاتصال بالخادم. تأكد من اتصالك بالإنترنت وأن الخادم متاح.',
        );

      case DioExceptionType.cancel:
        return const ApiException(
          message: 'تم إلغاء الطلب.',
        );

      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'خطأ في شهادة الأمان للاتصال بالخادم.',
        );

      case DioExceptionType.badResponse:
        return _handleBadResponse(error.response);

      case DioExceptionType.unknown:
        if (error.error is SocketException) {
          return const ApiException(
            message: 'لا يوجد اتصال بالإنترنت. يرجى التحقق من الشبكة.',
          );
        }
        return const ApiException(
          message: 'تعذر إتمام الطلب بسبب خطأ في الاتصال.',
        );
    }
  }

  static ApiException _handleBadResponse(Response<dynamic>? response) {
    final int? statusCode = response?.statusCode;
    final dynamic data = response?.data;

    // محاولة قراءة ProblemDetails أو HttpValidationProblemDetails
    final parsed = _parseProblemDetails(data, statusCode);
    if (parsed != null) {
      return parsed;
    }

    // معالجة رموز الحالة القياسية في حال عدم وجود جسم ProblemDetails
    switch (statusCode) {
      case 400:
        return ApiException(
          statusCode: statusCode,
          message: 'البيانات المرسلة غير صالحة. يرجى مراجعة المدخلات.',
        );
      case 401:
        return ApiException(
          statusCode: statusCode,
          isUnauthorized: true,
          message: 'انتهت صلاحية الجلسة أو بيانات الدخول غير صحيحة.',
        );
      case 403:
        return ApiException(
          statusCode: statusCode,
          message: 'ليس لديك صلاحية لتنفيذ هذا الإجراء.',
        );
      case 404:
        return ApiException(
          statusCode: statusCode,
          message: 'العنصر أو المسار المطلوب غير موجود.',
        );
      case 409:
        return ApiException(
          statusCode: statusCode,
          message: 'يوجد تعارض مع بيانات مسجلة مسبقاً.',
        );
      case 422:
        return ApiException(
          statusCode: statusCode,
          message: 'تعذر معالجة البيانات المدخلة.',
        );
      case 500:
      case 502:
      case 503:
      case 504:
        return ApiException(
          statusCode: statusCode,
          message: 'حدث خطأ في الخادم ($statusCode). يرجى المحاولة لاحقاً.',
        );
      default:
        return ApiException(
          statusCode: statusCode,
          message: 'فشل الطلب برمز الحالة: ${statusCode ?? "غير معروف"}.',
        );
    }
  }

  /// تحليل استجابة ProblemDetails / HttpValidationProblemDetails الخاصة بـ ASP.NET Core.
  static ApiException? _parseProblemDetails(dynamic data, int? statusCode) {
    if (data is String && data.trim().isNotEmpty) {
      return ApiException(
        statusCode: statusCode,
        isUnauthorized: statusCode == 401,
        message: data.trim(),
      );
    }

    if (data is! Map) {
      return null;
    }

    final map = Map<String, dynamic>.from(data);
    final int? effectiveStatus =
        (map['status'] is int) ? map['status'] as int : statusCode;
    final String? title = map['title']?.toString();
    final String? detail = map['detail']?.toString();
    final dynamic rawErrors = map['errors'];

    // جمع أخطاء التحقق من الحقول (Validation Errors)
    final List<String> extractedErrors = [];
    if (rawErrors is Map) {
      rawErrors.forEach((key, value) {
        final String code = key.toString();
        if (value is List) {
          for (final item in value) {
            extractedErrors.add(_translateIdentityError(code, item.toString()));
          }
        } else if (value != null) {
          extractedErrors.add(_translateIdentityError(code, value.toString()));
        }
      });
    }

    if (extractedErrors.isNotEmpty) {
      return ApiException(
        statusCode: effectiveStatus,
        isUnauthorized: effectiveStatus == 401,
        errors: extractedErrors,
        message: extractedErrors.join('\n'),
      );
    }

    // في حالة فشل تسجيل الدخول يرسل السيرفر: title: "Unauthorized", detail: "Failed"
    if (effectiveStatus == 401) {
      final bool isFailedLogin =
          detail?.toLowerCase() == 'failed' || detail?.toLowerCase() == 'lockedout';
      return ApiException(
        statusCode: 401,
        isUnauthorized: true,
        message: isFailedLogin
            ? (detail?.toLowerCase() == 'lockedout'
                ? 'تم قفل الحساب مؤقتاً بسبب محاولات دخول متكررة.'
                : 'البريد الإلكتروني أو كلمة المرور غير صحيحة.')
            : 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى.',
      );
    }

    if (detail != null && detail.trim().isNotEmpty) {
      return ApiException(
        statusCode: effectiveStatus,
        message: detail.trim(),
      );
    }

    if (title != null && title.trim().isNotEmpty) {
      return ApiException(
        statusCode: effectiveStatus,
        message: _translateTitle(title.trim(), effectiveStatus),
      );
    }

    return null;
  }

  /// ترجمة أكواد أخطاء ASP.NET Identity الشائعة إلى العربية.
  static String _translateIdentityError(String code, String fallback) {
    switch (code) {
      case 'DuplicateUserName':
      case 'DuplicateEmail':
        return 'هذا البريد الإلكتروني مسجل مسبقاً.';
      case 'InvalidEmail':
        return 'صيغة البريد الإلكتروني غير صحيحة.';
      case 'PasswordTooShort':
        return 'كلمة المرور قصيرة جداً (يجب أن لا تقل عن 6 أحرف).';
      case 'PasswordRequiresNonAlphanumeric':
        return 'يجب أن تحتوي كلمة المرور على رمز خاص واحد على الأقل (مثل @ أو # أو !).';
      case 'PasswordRequiresDigit':
        return 'يجب أن تحتوي كلمة المرور على رقم واحد على الأقل.';
      case 'PasswordRequiresLower':
        return 'يجب أن تحتوي كلمة المرور على حرف إنجليزي صغير (a-z) على الأقل.';
      case 'PasswordRequiresUpper':
        return 'يجب أن تحتوي كلمة المرور على حرف إنجليزي كبير (A-Z) على الأقل.';
      case 'PasswordMismatch':
        return 'كلمة المرور غير مطابقة.';
      case 'Name':
      case 'name':
        return 'اسم القسم غير صالح أو مطلوب.';
      default:
        return fallback;
    }
  }

  static String _translateTitle(String title, int? statusCode) {
    final lower = title.toLowerCase();
    if (lower.contains('one or more validation errors')) {
      return 'يوجد خطأ في البيانات المدخلة. يرجى التحقق والمحاولة مجدداً.';
    }
    if (lower == 'bad request') {
      return 'الطلب غير صالح (400). يرجى التحقق من البيانات المرسلة.';
    }
    if (lower == 'not found') {
      return 'العنصر المطلوب غير موجود (404).';
    }
    if (statusCode != null && statusCode >= 500) {
      return 'حدث خطأ داخلي في الخادم ($statusCode).';
    }
    return title;
  }
}
