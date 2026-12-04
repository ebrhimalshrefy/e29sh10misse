import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/storage/token_storage_service.dart';
import '../routes/app_pages.dart';

/// حارس المسارات (AuthGuardMiddleware) باستخدام GetX:
/// - يمنع المستخدم غير المسجل من الوصول إلى شاشة الأقسام ويعيده لشاشة الدخول.
/// - ينفذ Auto-Login للمستخدم المسجل عند وجود توكن محفوظ في GetStorage.
class AuthGuardMiddleware extends GetMiddleware {
  AuthGuardMiddleware({
    this._tokenStorage,
    super.priority = 1,
  });

  final TokenStorageService? _tokenStorage;

  TokenStorageService get _storage =>
      _tokenStorage ?? Get.find<TokenStorageService>();

  @override
  RouteSettings? redirect(String? route) {
    final hasToken = _storage.hasValidToken;

    // حماية مسار الأقسام: لا يسمح بالدخول دون توكن صالح محفوظ
    if (route == AppRoutes.categories && !hasToken) {
      return const RouteSettings(name: AppRoutes.login);
    }

    // تنفيذ Auto-Login: إذا كان التوكن محفوظاً وحاول فتح الدخول أو التسجيل يتم توجيهه للأقسام
    if ((route == AppRoutes.login || route == AppRoutes.register) &&
        hasToken) {
      return const RouteSettings(name: AppRoutes.categories);
    }

    return null;
  }
}
