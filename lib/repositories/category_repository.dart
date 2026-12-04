import '../core/network/api_error_handler.dart';
import '../core/network/dio_client.dart';
import '../models/category_model.dart';

/// مستودع الأقسام المسؤول عن تنفيذ عمليات CRUD الحقيقية مع /api/Categories.
class CategoryRepository {
  CategoryRepository({required this._dioClient});

  final DioClient _dioClient;

  static const String _categoriesEndpoint = '/api/Categories';

  /// جلب جميع الأقسام عبر GET /api/Categories
  Future<List<CategoryModel>> getCategories() async {
    final response = await _dioClient.get<dynamic>(_categoriesEndpoint);
    final data = response.data;

    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }

    throw const ApiException(
      message: 'صيغة البيانات المستلمة من الخادم غير متوقعة.',
    );
  }

  /// جلب قسم محدد عبر GET /api/Categories/{id}
  Future<CategoryModel> getCategoryById(int id) async {
    final response =
        await _dioClient.get<Map<String, dynamic>>('$_categoriesEndpoint/$id');
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'لم يتم العثور على بيانات القسم.');
    }
    return CategoryModel.fromJson(data);
  }

  /// إضافة قسم جديد عبر POST /api/Categories
  Future<CategoryModel> createCategory(String name) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      _categoriesEndpoint,
      data: CategoryModel.toCreateJson(name),
    );

    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'تم إنشاء القسم ولكن لم يُرجع الخادم بياناته.',
      );
    }

    return CategoryModel.fromJson(data);
  }

  /// تعديل اسم قسم موجود عبر PUT /api/Categories/{id}
  Future<void> updateCategory(CategoryModel category) async {
    await _dioClient.put<dynamic>(
      '$_categoriesEndpoint/${category.id}',
      data: category.toUpdateJson(),
    );
  }

  /// حذف قسم عبر DELETE /api/Categories/{id}
  Future<void> deleteCategory(int id) async {
    await _dioClient.delete<dynamic>('$_categoriesEndpoint/$id');
  }
}
