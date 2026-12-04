import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/api_error_handler.dart';
import '../core/storage/token_storage_service.dart';
import '../repositories/auth_repository.dart';
import '../routes/app_pages.dart';

/// متحكم المصادقة باستخدام GetX لإدارة تسجيل الدخول وإنشاء الحساب وتسجيل الخروج.
class AuthController extends GetxController {
  AuthController({
    required this._authRepository,
    required this._tokenStorage,
  });

  final AuthRepository _authRepository;
  final TokenStorageService _tokenStorage;

  // حالات التفاعل في واجهات المصادقة
  final isLoading = false.obs;
  final errorMessage = RxnString();
  final currentUserEmail = ''.obs;

  @override
  void onInit() {
    super.onInit();
    currentUserEmail.value = _tokenStorage.userEmail ?? '';
  }

  /// التحقق من صحة البريد الإلكتروني
  String? validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'يرجى إدخال البريد الإلكتروني';
    }
    if (!GetUtils.isEmail(email)) {
      return 'صيغة البريد الإلكتروني غير صحيحة';
    }
    return null;
  }

  /// التحقق من صحة كلمة المرور عند تسجيل الدخول
  String? validateLoginPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'يرجى إدخال كلمة المرور';
    }
    if (password.length < 6) {
      return 'كلمة المرور يجب أن لا تقل عن 6 أحرف';
    }
    return null;
  }

  /// التحقق من صحة كلمة المرور وفق شروط ASP.NET Identity عند إنشاء حساب جديد
  String? validateRegisterPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'يرجى إدخال كلمة المرور';
    }
    if (password.length < 6) {
      return 'يجب أن لا تقل كلمة المرور عن 6 أحرف';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'يجب أن تحتوي كلمة المرور على حرف إنجليزي كبير (A-Z)';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'يجب أن تحتوي كلمة المرور على حرف إنجليزي صغير (a-z)';
    }
    if (!RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      return 'يجب أن تحتوي كلمة المرور على رمز خاص (مثل @ أو # أو !)';
    }
    return null;
  }

  /// التحقق من تطابق تأكيد كلمة المرور
  String? validateConfirmPassword(String? value, String originalPassword) {
    if (value == null || value.isEmpty) {
      return 'يرجى تأكيد كلمة المرور';
    }
    if (value != originalPassword) {
      return 'كلمتا المرور غير متطابقتين';
    }
    return null;
  }

  /// تسجيل الدخول وحفظ التوكن والانتقال إلى شاشة الأقسام
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final tokens = await _authRepository.login(
        email: email.trim(),
        password: password,
      );

      await _tokenStorage.saveSession(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        userEmail: email.trim(),
      );
      currentUserEmail.value = email.trim();

      _showFeedbackSnackbar(
        title: 'أهلاً بك',
        message: 'تم تسجيل الدخول بنجاح',
        isError: false,
      );

      Get.offAllNamed(AppRoutes.categories);
      return true;
    } on ApiException catch (e) {
      errorMessage.value = e.message;
      _showFeedbackSnackbar(
        title: 'تعذر تسجيل الدخول',
        message: e.message,
        isError: true,
      );
      return false;
    } catch (e) {
      final message = ApiErrorHandler.getErrorMessage(e);
      errorMessage.value = message;
      _showFeedbackSnackbar(
        title: 'خطأ',
        message: message,
        isError: true,
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// إنشاء حساب جديد عبر /register ثم الانتقال لشاشة تسجيل الدخول
  Future<bool> register({
    required String email,
    required String password,
  }) async {
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final cleanEmail = email.trim();
      await _authRepository.register(
        email: cleanEmail,
        password: password,
      );

      _showFeedbackSnackbar(
        title: 'تم بنجاح',
        message: 'تم إنشاء الحساب بنجاح، يمكنك الآن تسجيل الدخول',
        isError: false,
      );

      Get.offNamed(AppRoutes.login, arguments: {'email': cleanEmail});
      return true;
    } on ApiException catch (e) {
      errorMessage.value = e.message;
      _showFeedbackSnackbar(
        title: 'تعذر إنشاء الحساب',
        message: e.message,
        isError: true,
      );
      return false;
    } catch (e) {
      final message = ApiErrorHandler.getErrorMessage(e);
      errorMessage.value = message;
      _showFeedbackSnackbar(
        title: 'خطأ',
        message: message,
        isError: true,
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// تسجيل الخروج ومسح بيانات الجلسة المخزنة
  Future<void> logout({bool showMessage = true}) async {
    await _tokenStorage.clearAll();
    currentUserEmail.value = '';
    errorMessage.value = null;

    Get.offAllNamed(AppRoutes.login);

    if (showMessage) {
      _showFeedbackSnackbar(
        title: 'تم تسجيل الخروج',
        message: 'تم إنهاء الجلسة بنجاح',
        isError: false,
      );
    }
  }

  void clearError() {
    errorMessage.value = null;
  }

  void _showFeedbackSnackbar({
    required String title,
    required String message,
    required bool isError,
  }) {
    if (Get.testMode || !Get.isSnackbarOpen && Get.context == null) {
      return;
    }
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor:
          isError ? const Color(0xFFB91C1C) : const Color(0xFF047857),
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
      icon: Icon(
        isError ? Icons.error_outline : Icons.check_circle_outline,
        color: Colors.white,
      ),
    );
  }
}
