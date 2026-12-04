/// نموذج القسم (Category) المطابق لمخطط Swagger في الـ API:
/// { "id": int, "name": String, "createAt": DateTime }
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.createAt,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createAt']?.toString();
    DateTime? parsedDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      final dt = DateTime.tryParse(rawDate);
      // تجاهل القيمة الافتراضية لـ DateTime في .NET (0001-01-01) عند العرض
      if (dt != null && dt.year > 1900) {
        parsedDate = dt.toLocal();
      }
    }

    return CategoryModel(
      id: (json['id'] is int)
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      createAt: parsedDate,
    );
  }

  final int id;
  final String name;
  final DateTime? createAt;

  /// صيغة البيانات المرسلة عند إنشاء قسم جديد (POST /api/Categories)
  static Map<String, dynamic> toCreateJson(String name) {
    return {
      'name': name.trim(),
      'createAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// صيغة البيانات المرسلة عند تعديل القسم (PUT /api/Categories/{id})
  /// يتطلب الخادم تطابق id في الجسم مع id في المسار.
  Map<String, dynamic> toUpdateJson() {
    return {
      'id': id,
      'name': name.trim(),
      'createAt': (createAt ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }

  CategoryModel copyWith({
    int? id,
    String? name,
    DateTime? createAt,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      createAt: createAt ?? this.createAt,
    );
  }
}
