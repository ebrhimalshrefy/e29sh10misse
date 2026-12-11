import 'package:get/get.dart';

import '../controllers/category_controller.dart';
import '../core/database/category_local_source.dart';
import '../core/network/dio_client.dart';
import '../core/network/network_service.dart';
import '../middleware/auth_guard_middleware.dart';
import '../repositories/category_repository.dart';
import '../screens/categories_screen.dart';
import '../screens/login_screen.dart';
import '../screens/register_screen.dart';

/// تعريف أسماء المسارات الثابتة في التطبيق.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String register = '/register';
  static const String categories = '/categories';
}

/// ربط الصفحات مع GetX و AuthGuardMiddleware وحقن التبعيات.
class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
      middlewares: [AuthGuardMiddleware()],
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterScreen(),
      middlewares: [AuthGuardMiddleware()],
    ),
    GetPage(
      name: AppRoutes.categories,
      page: () => const CategoriesScreen(),
      middlewares: [AuthGuardMiddleware()],
      binding: BindingsBuilder(() {
        if (!Get.isRegistered<CategoryRepository>()) {
          Get.lazyPut<CategoryRepository>(
            () => CategoryRepository(
              localSource: Get.find<CategoryLocalSource>(),
              dioClient: Get.find<DioClient>(),
            ),
          );
        }
        if (!Get.isRegistered<CategoryController>()) {
          Get.lazyPut<CategoryController>(
            () => CategoryController(
              categoryRepository: Get.find<CategoryRepository>(),
              networkService: Get.isRegistered<NetworkService>()
                  ? Get.find<NetworkService>()
                  : null,
            ),
          );
        }
      }),
    ),
  ];
}
