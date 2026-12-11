import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/api_error_handler.dart';
import '../core/network/network_service.dart';
import '../models/local_category.dart';
import '../repositories/category_repository.dart';

/// متحكم إدارة الأقسام بنمط Offline-First باستخدام GetX:
/// - يقرأ ويكتب في التخزين المحلي أولاً عبر CategoryRepository.
/// - يراقب حالة الاتصال عبر NetworkService لتشغيل المزامنة تلقائياً عند عودة الإنترنت.
class CategoryController extends GetxController {
  CategoryController({
    required CategoryRepository categoryRepository,
    NetworkService? networkService,
  })  : _categoryRepository = categoryRepository,
        _networkService = networkService;

  final CategoryRepository _categoryRepository;
  final NetworkService? _networkService;

  // القائمة الكاملة للأقسام المحلية النشطة وحالة البحث
  final categories = <LocalCategory>[].obs;
  final searchQuery = ''.obs;

  // حالات الواجهة والمزامنة التفاعلية
  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final isSyncing = false.obs;
  final pendingCount = 0.obs;
  final errorMessage = RxnString();

  Worker? _connectivityWorker;

  NetworkService? get _resolvedNetworkService {
    if (_networkService != null) {
      return _networkService;
    }
    if (Get.isRegistered<NetworkService>()) {
      return Get.find<NetworkService>();
    }
    return null;
  }

  bool get isOnline => _resolvedNetworkService?.isOnline.value ?? true;

  /// الأقسام المفلترة حسب نص البحث
  List<LocalCategory> get filteredCategories {
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isEmpty) {
      return categories;
    }
    return categories
        .where((c) => c.name.toLowerCase().contains(query))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();

    final net = _resolvedNetworkService;
    if (net != null) {
      // عند عودة الاتصال تلقائياً، نُشغّل المزامنة ثنائية المراحل
      _connectivityWorker = ever<bool>(net.isOnline, (online) {
        if (online) {
          syncWithServer(silent: true);
        }
      });
    }

    fetchCategories();
  }

  @override
  void onClose() {
    _connectivityWorker?.dispose();
    super.onClose();
  }

  /// التحقق من صحة اسم القسم
  String? validateCategoryName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) {
      return 'يرجى إدخال اسم القسم';
    }
    if (name.length < 2) {
      return 'اسم القسم يجب أن يكون حرفين على الأقل';
    }
    if (name.length > 100) {
      return 'اسم القسم يجب أن لا يتجاوز 100 حرف';
    }
    return null;
  }

  /// تحميل البيانات المحلية وتحديث عداد العمليات المعلقة
  Future<void> loadLocalCategories() async {
    final localItems = await _categoryRepository.getLocalCategories();
    final pending = await _categoryRepository.getPendingCount();
    categories.assignAll(localItems);
    pendingCount.value = pending;
  }

  /// جلب الأقسام من التخزين المحلي أولاً، ثم المزامنة مع الخادم إذا كان الاتصال متاحاً
  Future<void> fetchCategories({bool isRefresh = false}) async {
    if (!isRefresh && categories.isEmpty) {
      isLoading.value = true;
    }
    errorMessage.value = null;

    try {
      await loadLocalCategories();
      isLoading.value = false;

      final net = _resolvedNetworkService;
      final online = isRefresh && net != null
          ? await net.checkConnection()
          : (net?.isOnline.value ?? true);

      if (online) {
        await syncWithServer(silent: !isRefresh);
      } else if (isRefresh) {
        _showSnackbar(
          title: 'وضع عدم الاتصال',
          message: 'لا يوجد اتصال بالإنترنت، يتم عرض البيانات المحفوظة محلياً.',
          isError: false,
          isWarning: true,
        );
      }
    } catch (e) {
      final message = ApiErrorHandler.getErrorMessage(e);
      if (categories.isEmpty) {
        errorMessage.value = message;
      } else {
        _showSnackbar(
          title: 'تعذر التحديث',
          message: message,
          isError: true,
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// تشغيل المزامنة ثنائية المراحل مع الخادم
  Future<void> syncWithServer({bool silent = false}) async {
    if (isSyncing.value) {
      return;
    }

    final net = _resolvedNetworkService;
    if (net != null && !net.isOnline.value) {
      if (!silent) {
        _showSnackbar(
          title: 'لا يوجد اتصال',
          message: 'تعذر المزامنة حالياً، ستتم المزامنة تلقائياً فور عودة الإنترنت.',
          isError: false,
          isWarning: true,
        );
      }
      return;
    }

    isSyncing.value = true;
    try {
      final result = await _categoryRepository.sync();
      await loadLocalCategories();

      if (result.hasRollbacks) {
        _showSnackbar(
          title: 'تراجع تلقائي من الخادم',
          message: result.rolledBackMessages.join('\n'),
          isError: false,
          isWarning: true,
        );
      }

      if (result.hasError) {
        if (!silent) {
          _showSnackbar(
            title: 'تعذرت المزامنة',
            message: result.errorMessage!,
            isError: true,
          );
        }
      } else if (!silent) {
        final totalChanges = result.pushedCount + result.pulledCount;
        _showSnackbar(
          title: 'تمت المزامنة',
          message: totalChanges > 0
              ? 'تمت مزامنة البيانات مع الخادم بنجاح'
              : 'جميع البيانات محدّثة ومتزامنة',
          isError: false,
        );
      }
    } catch (e) {
      if (!silent) {
        _showSnackbar(
          title: 'خطأ في المزامنة',
          message: ApiErrorHandler.getErrorMessage(e),
          isError: true,
        );
      }
    } finally {
      isSyncing.value = false;
    }
  }

  /// إضافة قسم جديد محلياً أولاً (Offline-First) ثم محاولة المزامنة إذا كان الاتصال متاحاً
  Future<bool> addCategory(String name) async {
    isSubmitting.value = true;

    try {
      final created = await _categoryRepository.createCategory(name.trim());
      await loadLocalCategories();

      if (isOnline) {
        _showSnackbar(
          title: 'تمت الإضافة',
          message: 'تم إضافة القسم "${created.name}" وجارٍ مزامنته',
          isError: false,
        );
        // مزامنة فورية دون تعطيل إغلاق نافذة الإضافة
        syncWithServer(silent: true);
      } else {
        _showSnackbar(
          title: 'تم الحفظ محلياً',
          message: 'تم حفظ القسم "${created.name}" وسيتم رفعه عند عودة الاتصال',
          isError: false,
          isWarning: true,
        );
      }
      return true;
    } catch (e) {
      _showSnackbar(
        title: 'فشل الإضافة',
        message: ApiErrorHandler.getErrorMessage(e),
        isError: true,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// تعديل اسم قسم محلياً أولاً (Offline-First) ثم محاولة المزامنة إذا كان الاتصال متاحاً
  Future<bool> updateCategory(LocalCategory category, String newName) async {
    isSubmitting.value = true;

    try {
      final updated =
          await _categoryRepository.updateCategory(category, newName.trim());
      await loadLocalCategories();

      if (isOnline) {
        _showSnackbar(
          title: 'تم التعديل',
          message: 'تم تحديث اسم القسم إلى "${updated.name}"',
          isError: false,
        );
        syncWithServer(silent: true);
      } else {
        _showSnackbar(
          title: 'تم الحفظ محلياً',
          message:
              'تم تعديل "${updated.name}" محلياً وسيتم تحديثه على الخادم عند عودة الاتصال',
          isError: false,
          isWarning: true,
        );
      }
      return true;
    } catch (e) {
      _showSnackbar(
        title: 'فشل التعديل',
        message: ApiErrorHandler.getErrorMessage(e),
        isError: true,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// الحذف من الهاتف فقط (مسح من التخزين المحلي دون المساس بالخادم)
  Future<bool> deleteFromPhoneOnly(LocalCategory category) async {
    isSubmitting.value = true;

    try {
      await _categoryRepository.removeFromPhoneOnly(category.localId);
      await loadLocalCategories();

      _showSnackbar(
        title: 'تمت الإزالة من الهاتف',
        message: 'تم حذف "${category.name}" من التخزين المحلي فقط',
        isError: false,
      );
      return true;
    } catch (e) {
      _showSnackbar(
        title: 'فشل الحذف',
        message: ApiErrorHandler.getErrorMessage(e),
        isError: true,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// الحذف النهائي (من الهاتف والخادم)
  Future<bool> deletePermanentlyFromBoth(LocalCategory category) async {
    isSubmitting.value = true;

    try {
      await _categoryRepository.deletePermanentlyFromBoth(category);
      await loadLocalCategories();

      if (category.serverId == null) {
        _showSnackbar(
          title: 'تم الحذف',
          message: 'تم حذف القسم المحلي "${category.name}" نهائياً',
          isError: false,
        );
      } else if (isOnline) {
        _showSnackbar(
          title: 'تم الحذف',
          message: 'تم حذف القسم "${category.name}" وجارٍ مزامنة الحذف مع الخادم',
          isError: false,
        );
        syncWithServer(silent: true);
      } else {
        _showSnackbar(
          title: 'بانتظار المزامنة',
          message:
              'تم تعليم "${category.name}" للحذف وسيُحذف من الخادم عند عودة الاتصال',
          isError: false,
          isWarning: true,
        );
      }
      return true;
    } catch (e) {
      _showSnackbar(
        title: 'فشل الحذف',
        message: ApiErrorHandler.getErrorMessage(e),
        isError: true,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void _showSnackbar({
    required String title,
    required String message,
    required bool isError,
    bool isWarning = false,
  }) {
    if (Get.testMode || (!Get.isSnackbarOpen && Get.context == null)) {
      return;
    }
    final Color bgColor = isError
        ? const Color(0xFFB91C1C)
        : isWarning
            ? const Color(0xFFB45309)
            : const Color(0xFF047857);

    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: bgColor,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
      icon: Icon(
        isError
            ? Icons.error_outline
            : isWarning
                ? Icons.sync_problem_rounded
                : Icons.check_circle_outline,
        color: Colors.white,
      ),
    );
  }
}
