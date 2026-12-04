import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'controllers/auth_controller.dart';
import 'core/network/dio_client.dart';
import 'core/storage/token_storage_service.dart';
import 'repositories/auth_repository.dart';
import 'routes/app_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة GetStorage قبل قراءة التوكن لتشغيل Auto-Login و AuthGuardMiddleware
  await GetStorage.init();
  _initCoreDependencies();

  runApp(const CategoriesManagementApp());
}

/// تسجيل الخدمات الأساسية بشكل دائم في حاوية GetX.
void _initCoreDependencies() {
  final tokenStorage = Get.put<TokenStorageService>(
    TokenStorageService(),
    permanent: true,
  );

  final dioClient = Get.put<DioClient>(
    DioClient(
      tokenStorage: tokenStorage,
      onSessionExpired: _handleSessionExpired,
    ),
    permanent: true,
  );

  final authRepository = Get.put<AuthRepository>(
    AuthRepository(dioClient: dioClient),
    permanent: true,
  );

  Get.put<AuthController>(
    AuthController(
      authRepository: authRepository,
      tokenStorage: tokenStorage,
    ),
    permanent: true,
  );
}

/// إعادة توجيه المستخدم إلى شاشة تسجيل الدخول عند انتهاء صلاحية الجلسة وفشل تجديد التوكن.
void _handleSessionExpired() {
  if (Get.isRegistered<AuthController>()) {
    Get.find<AuthController>().currentUserEmail.value = '';
  }

  if (Get.currentRoute != AppRoutes.login) {
    Get.offAllNamed(AppRoutes.login);
    if (!Get.testMode && Get.context != null) {
      Get.snackbar(
        'انتهت الجلسة',
        'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFB91C1C),
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 12,
      );
    }
  }
}

class CategoriesManagementApp extends StatelessWidget {
  const CategoriesManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1E40AF);

    return GetMaterialApp(
      title: 'إدارة الأقسام',
      debugShowCheckedModeBanner: false,

      // دعم اللغة العربية واتجاه RTL بالكامل في جميع عناصر التطبيق
      locale: const Locale('ar'),
      fallbackLocale: const Locale('ar'),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: primaryColor, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDC2626)),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.6),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),

      // يبدأ التطبيق بمسار الأقسام ليقوم AuthGuardMiddleware بتنفيذ Auto-Login
      // أو إعادة التوجيه التلقائي إلى شاشة تسجيل الدخول عند عدم وجود توكن.
      initialRoute: AppRoutes.categories,
      getPages: AppPages.pages,
    );
  }
}
