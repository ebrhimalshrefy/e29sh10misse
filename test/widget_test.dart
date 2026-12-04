import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:categories_management_app/controllers/auth_controller.dart';
import 'package:categories_management_app/controllers/category_controller.dart';
import 'package:categories_management_app/core/network/api_error_handler.dart';
import 'package:categories_management_app/core/network/auth_interceptor.dart';
import 'package:categories_management_app/core/network/dio_client.dart';
import 'package:categories_management_app/core/storage/token_storage_service.dart';
import 'package:categories_management_app/middleware/auth_guard_middleware.dart';
import 'package:categories_management_app/models/category_model.dart';
import 'package:categories_management_app/repositories/auth_repository.dart';
import 'package:categories_management_app/repositories/category_repository.dart';
import 'package:categories_management_app/routes/app_pages.dart';
import 'package:categories_management_app/screens/categories_screen.dart';
import 'package:categories_management_app/screens/login_screen.dart';
import 'package:categories_management_app/screens/register_screen.dart';

/// تنفيذ ذاكرة مؤقتة لـ TokenStorageService لتجربة الاختبارات دون الحاجة لنظام الملفات.
class InMemoryTokenStorageService implements TokenStorageService {
  String? _accessToken;
  String? _refreshToken;
  String? _userEmail;

  @override
  String? get accessToken => _accessToken;

  @override
  String? get refreshToken => _refreshToken;

  @override
  String? get userEmail => _userEmail;

  @override
  bool get hasValidToken =>
      _accessToken != null && _accessToken!.trim().isNotEmpty;

  @override
  Future<void> saveAccessToken(String token) async {
    _accessToken = token;
  }

  @override
  Future<void> saveRefreshToken(String token) async {
    _refreshToken = token;
  }

  @override
  Future<void> saveUserEmail(String email) async {
    _userEmail = email;
  }

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? userEmail,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      _userEmail = userEmail.trim();
    }
  }

  @override
  Future<void> deleteAccessToken() async => _accessToken = null;

  @override
  Future<void> deleteRefreshToken() async => _refreshToken = null;

  @override
  Future<void> deleteUserEmail() async => _userEmail = null;

  @override
  Future<void> clearAll() async {
    _accessToken = null;
    _refreshToken = null;
    _userEmail = null;
  }
}

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository()
      : super(dioClient: DioClient(tokenStorage: InMemoryTokenStorageService()));

  @override
  Future<AuthTokensModel> login({
    required String email,
    required String password,
  }) async {
    return const AuthTokensModel(
      accessToken: 'fake-access-token',
      refreshToken: 'fake-refresh-token',
      expiresIn: 3600,
    );
  }

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {}
}

class FakeCategoryRepository extends CategoryRepository {
  FakeCategoryRepository()
      : super(dioClient: DioClient(tokenStorage: InMemoryTokenStorageService()));

  List<CategoryModel> items = [];
  bool shouldThrowOnFetch = false;

  @override
  Future<List<CategoryModel>> getCategories() async {
    if (shouldThrowOnFetch) {
      throw const ApiException(message: 'تعذر الاتصال بالخادم.');
    }
    return List<CategoryModel>.from(items);
  }

  @override
  Future<CategoryModel> createCategory(String name) async {
    final created = CategoryModel(
      id: items.length + 1,
      name: name,
      createAt: DateTime(2026, 12, 2, 10, 0),
    );
    items.add(created);
    return created;
  }

  @override
  Future<void> updateCategory(CategoryModel category) async {
    final idx = items.indexWhere((e) => e.id == category.id);
    if (idx != -1) {
      items[idx] = category;
    }
  }

  @override
  Future<void> deleteCategory(int id) async {
    items.removeWhere((e) => e.id == id);
  }
}

Widget _wrapWithRtlGetMaterialApp(Widget home) {
  return GetMaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  group('CategoryModel tests', () {
    test('parses JSON and handles ASP.NET default date gracefully', () {
      final model = CategoryModel.fromJson({
        'id': 4,
        'name': 'إلكترونيات',
        'createAt': '0001-01-01T00:00:00',
      });
      expect(model.id, 4);
      expect(model.name, 'إلكترونيات');
      expect(model.createAt, isNull);
    });

    test('toUpdateJson includes matching id and trimmed name', () {
      const model = CategoryModel(id: 7, name: '  كتب  ');
      final json = model.toUpdateJson();
      expect(json['id'], 7);
      expect(json['name'], 'كتب');
    });
  });

  group('ApiErrorHandler tests', () {
    test('extracts ProblemDetails validation errors in Arabic', () {
      final err = dio.DioException(
        requestOptions: dio.RequestOptions(path: '/register'),
        type: dio.DioExceptionType.badResponse,
        response: dio.Response(
          requestOptions: dio.RequestOptions(path: '/register'),
          statusCode: 400,
          data: {
            'title': 'One or more validation errors occurred.',
            'status': 400,
            'errors': {
              'PasswordTooShort': ['Passwords must be at least 6 characters.'],
            },
          },
        ),
      );
      final handled = ApiErrorHandler.handle(err);
      expect(handled.statusCode, 400);
      expect(handled.message, contains('6 أحرف'));
    });

    test('translates login 401 Failed response properly', () {
      final err = dio.DioException(
        requestOptions: dio.RequestOptions(path: '/login'),
        type: dio.DioExceptionType.badResponse,
        response: dio.Response(
          requestOptions: dio.RequestOptions(path: '/login'),
          statusCode: 401,
          data: {
            'title': 'Unauthorized',
            'status': 401,
            'detail': 'Failed',
          },
        ),
      );
      final handled = ApiErrorHandler.handle(err);
      expect(handled.isUnauthorized, isTrue);
      expect(handled.message, 'البريد الإلكتروني أو كلمة المرور غير صحيحة.');
    });
  });

  group('AuthGuardMiddleware tests', () {
    test('redirects unauthenticated user from categories to login', () {
      final storage = InMemoryTokenStorageService();
      final middleware = AuthGuardMiddleware(tokenStorage: storage);

      final result = middleware.redirect(AppRoutes.categories);
      expect(result?.name, AppRoutes.login);
    });

    test('allows authenticated user to access categories', () async {
      final storage = InMemoryTokenStorageService();
      await storage.saveAccessToken('valid-token');
      final middleware = AuthGuardMiddleware(tokenStorage: storage);

      final result = middleware.redirect(AppRoutes.categories);
      expect(result, isNull);
    });

    test('auto-login redirects authenticated user from login to categories',
        () async {
      final storage = InMemoryTokenStorageService();
      await storage.saveAccessToken('valid-token');
      final middleware = AuthGuardMiddleware(tokenStorage: storage);

      final result = middleware.redirect(AppRoutes.login);
      expect(result?.name, AppRoutes.categories);
    });
  });

  group('Screens widget tests', () {
    testWidgets('LoginScreen renders Arabic RTL UI and validates empty inputs',
        (tester) async {
      final storage = InMemoryTokenStorageService();
      Get.put<AuthController>(
        AuthController(
          authRepository: FakeAuthRepository(),
          tokenStorage: storage,
        ),
      );

      await tester.pumpWidget(_wrapWithRtlGetMaterialApp(const LoginScreen()));
      await tester.pumpAndSettle();

      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('البريد الإلكتروني'), findsOneWidget);
      expect(find.text('كلمة المرور'), findsOneWidget);

      await tester.tap(find.text('دخول'));
      await tester.pumpAndSettle();

      expect(find.text('يرجى إدخال البريد الإلكتروني'), findsOneWidget);
      expect(find.text('يرجى إدخال كلمة المرور'), findsOneWidget);
    });

    testWidgets('RegisterScreen validates password confirmation mismatch',
        (tester) async {
      final storage = InMemoryTokenStorageService();
      Get.put<AuthController>(
        AuthController(
          authRepository: FakeAuthRepository(),
          tokenStorage: storage,
        ),
      );

      await tester.pumpWidget(
        _wrapWithRtlGetMaterialApp(const RegisterScreen()),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'user@example.com');
      await tester.enterText(fields.at(1), 'Test@1234');
      await tester.enterText(fields.at(2), 'Different@1234');

      await tester.ensureVisible(find.text('إنشاء الحساب'));
      await tester.tap(find.text('إنشاء الحساب'));
      await tester.pumpAndSettle();

      expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);
    });

    testWidgets(
        'CategoriesScreen shows empty, loaded, add, edit, and delete dialogs',
        (tester) async {
      final storage = InMemoryTokenStorageService();
      final authRepo = FakeAuthRepository();
      final catRepo = FakeCategoryRepository();

      Get.put<AuthController>(
        AuthController(authRepository: authRepo, tokenStorage: storage),
      );
      final catController = Get.put<CategoryController>(
        CategoryController(categoryRepository: catRepo),
      );

      await tester.pumpWidget(
        _wrapWithRtlGetMaterialApp(const CategoriesScreen()),
      );
      await tester.pumpAndSettle();

      // Empty state initially
      expect(find.text('لا توجد أقسام حالياً'), findsOneWidget);

      // Add a category via dialog
      await tester.tap(find.text('إضافة قسم'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('إضافة قسم جديد'),
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField).last, 'الملابس');
      await tester.tap(find.text('إضافة'));
      await tester.pumpAndSettle();

      expect(find.text('الملابس'), findsOneWidget);

      // Edit category via dialog
      await tester.tap(find.byTooltip('تعديل'));
      await tester.pumpAndSettle();
      expect(find.text('تعديل القسم'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, 'الملابس الرياضية');
      await tester.tap(find.text('حفظ التعديل'));
      await tester.pumpAndSettle();

      expect(find.text('الملابس الرياضية'), findsOneWidget);

      // Delete confirmation dialog
      await tester.tap(find.byTooltip('حذف'));
      await tester.pumpAndSettle();
      expect(find.text('تأكيد الحذف'), findsOneWidget);

      await tester.tap(find.text('نعم، حذف'));
      await tester.pumpAndSettle();

      expect(catController.categories, isEmpty);
      expect(find.text('لا توجد أقسام حالياً'), findsOneWidget);
    });

    testWidgets('CategoriesScreen shows ErrorState and retries',
        (tester) async {
      final storage = InMemoryTokenStorageService();
      final authRepo = FakeAuthRepository();
      final catRepo = FakeCategoryRepository()..shouldThrowOnFetch = true;

      Get.put<AuthController>(
        AuthController(authRepository: authRepo, tokenStorage: storage),
      );
      Get.put<CategoryController>(
        CategoryController(categoryRepository: catRepo),
      );

      await tester.pumpWidget(
        _wrapWithRtlGetMaterialApp(const CategoriesScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('حدث خطأ أثناء تحميل البيانات'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);

      // Retry succeeds
      catRepo.shouldThrowOnFetch = false;
      catRepo.items = [const CategoryModel(id: 10, name: 'الأدوات المنزلية')];
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(find.text('الأدوات المنزلية'), findsOneWidget);
    });
  });

  group('AuthInterceptor tests', () {
    test('attaches Bearer token on protected requests and skips /login',
        () async {
      final storage = InMemoryTokenStorageService();
      await storage.saveAccessToken('my-jwt-token');

      final interceptor = AuthInterceptor(
        tokenStorage: storage,
        baseUrl: 'http://testapi13.runasp.net',
      );

      final protectedOptions = dio.RequestOptions(path: '/api/Categories');
      final protectedHandler = _RecordingRequestHandler();
      interceptor.onRequest(protectedOptions, protectedHandler);
      expect(
        protectedHandler.passedOptions?.headers['Authorization'],
        'Bearer my-jwt-token',
      );

      final loginOptions = dio.RequestOptions(path: '/login');
      final loginHandler = _RecordingRequestHandler();
      interceptor.onRequest(loginOptions, loginHandler);
      expect(loginHandler.passedOptions?.headers['Authorization'], isNull);
    });

    test('does not trigger sessionExpired on 401 from /login', () async {
      final storage = InMemoryTokenStorageService();
      await storage.saveSession(
        accessToken: 'old',
        refreshToken: 'ref',
      );
      bool expiredCalled = false;

      final interceptor = AuthInterceptor(
        tokenStorage: storage,
        baseUrl: 'http://testapi13.runasp.net',
        onSessionExpired: () => expiredCalled = true,
      );

      final err = dio.DioException(
        requestOptions: dio.RequestOptions(path: '/login'),
        type: dio.DioExceptionType.badResponse,
        response: dio.Response(
          requestOptions: dio.RequestOptions(path: '/login'),
          statusCode: 401,
        ),
      );
      final handler = _RecordingErrorHandler();
      await interceptor.onError(err, handler);

      expect(expiredCalled, isFalse);
      expect(handler.nextCalled, isTrue);
    });

    test('triggers sessionExpired and clears tokens when refreshToken missing',
        () async {
      final storage = InMemoryTokenStorageService();
      await storage.saveAccessToken('expired-access');
      bool expiredCalled = false;

      final interceptor = AuthInterceptor(
        tokenStorage: storage,
        baseUrl: 'http://testapi13.runasp.net',
        onSessionExpired: () => expiredCalled = true,
      );

      final err = dio.DioException(
        requestOptions: dio.RequestOptions(path: '/api/Categories'),
        type: dio.DioExceptionType.badResponse,
        response: dio.Response(
          requestOptions: dio.RequestOptions(path: '/api/Categories'),
          statusCode: 401,
        ),
      );
      final handler = _RecordingErrorHandler();
      await interceptor.onError(err, handler);

      expect(expiredCalled, isTrue);
      expect(storage.hasValidToken, isFalse);
      expect(handler.nextCalled, isTrue);
    });
  });
}

class _RecordingRequestHandler extends dio.RequestInterceptorHandler {
  dio.RequestOptions? passedOptions;

  @override
  void next(dio.RequestOptions requestOptions) {
    passedOptions = requestOptions;
  }
}

class _RecordingErrorHandler extends dio.ErrorInterceptorHandler {
  bool nextCalled = false;

  @override
  void next(dio.DioException err) {
    nextCalled = true;
  }
}
