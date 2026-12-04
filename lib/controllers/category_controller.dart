import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/api_error_handler.dart';
import '../models/category_model.dart';
import '../repositories/category_repository.dart';

/// متحكم إدارة الأقسام باستخدام GetX لإدارة الحالات (Loading, Error, Empty, Success)
/// وتنفيذ عمليات CRUD المرتبطة مباشرة بالـ API الحقيقي.
class CategoryController extends GetxController {
  CategoryController({required this._categoryRepository});

  final CategoryRepository _categoryRepository;

  // القائمة الكاملة للأقسام وحالة البحث
  final categories = <CategoryModel>[].obs;
  final searchQuery = ''.obs;

  // حالات الواجهة التفاعلية
  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final errorMessage = RxnString();

  /// الأقسام المفلترة حسب نص البحث
  List<CategoryModel> get filteredCategories {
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
    fetchCategories();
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

  /// جلب قائمة الأقسام من الـ API (يدعم التحميل الأولي والسحب للتحديث Pull-to-Refresh)
  Future<void> fetchCategories({bool isRefresh = false}) async {
    if (!isRefresh || categories.isEmpty) {
      isLoading.value = true;
    }
    errorMessage.value = null;

    try {
      final result = await _categoryRepository.getCategories();
      categories.assignAll(result);
    } on ApiException catch (e) {
      // في حال كان التحديث عبر السحب وهناك بيانات معروضة مسبقاً، نعرض تنبيهاً دون مسح القائمة
      if (isRefresh && categories.isNotEmpty) {
        _showSnackbar(
          title: 'تعذر التحديث',
          message: e.message,
          isError: true,
        );
      } else {
        errorMessage.value = e.message;
      }
    } catch (e) {
      final message = ApiErrorHandler.getErrorMessage(e);
      if (isRefresh && categories.isNotEmpty) {
        _showSnackbar(
          title: 'تعذر التحديث',
          message: message,
          isError: true,
        );
      } else {
        errorMessage.value = message;
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// إضافة قسم جديد عبر POST /api/Categories
  Future<bool> addCategory(String name) async {
    isSubmitting.value = true;

    try {
      final created = await _categoryRepository.createCategory(name.trim());
      categories.add(created);
      _showSnackbar(
        title: 'تمت الإضافة',
        message: 'تم إضافة القسم "${created.name}" بنجاح',
        isError: false,
      );
      return true;
    } on ApiException catch (e) {
      _showSnackbar(
        title: 'فشل الإضافة',
        message: e.message,
        isError: true,
      );
      return false;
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

  /// تعديل اسم قسم موجود عبر PUT /api/Categories/{id}
  Future<bool> updateCategory(CategoryModel category, String newName) async {
    isSubmitting.value = true;

    try {
      final updated = category.copyWith(name: newName.trim());
      await _categoryRepository.updateCategory(updated);

      final index = categories.indexWhere((c) => c.id == category.id);
      if (index != -1) {
        categories[index] = updated;
      } else {
        await fetchCategories(isRefresh: true);
      }

      _showSnackbar(
        title: 'تم التعديل',
        message: 'تم تحديث اسم القسم إلى "${updated.name}" بنجاح',
        isError: false,
      );
      return true;
    } on ApiException catch (e) {
      _showSnackbar(
        title: 'فشل التعديل',
        message: e.message,
        isError: true,
      );
      return false;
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

  /// حذف قسم عبر DELETE /api/Categories/{id}
  Future<bool> deleteCategory(CategoryModel category) async {
    isSubmitting.value = true;

    try {
      await _categoryRepository.deleteCategory(category.id);
      categories.removeWhere((c) => c.id == category.id);

      _showSnackbar(
        title: 'تم الحذف',
        message: 'تم حذف القسم "${category.name}" بنجاح',
        isError: false,
      );
      return true;
    } on ApiException catch (e) {
      _showSnackbar(
        title: 'فشل الحذف',
        message: e.message,
        isError: true,
      );
      return false;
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
