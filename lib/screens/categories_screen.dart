import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/category_controller.dart';
import '../models/category_model.dart';
import '../widgets/empty_widget.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';

/// الشاشة الرئيسية لإدارة الأقسام (عرض، إضافة، تعديل، حذف، بحث، وتحديث بالسحب).
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _searchController = TextEditingController();

  AuthController get _authController => Get.find<AuthController>();
  CategoryController get _categoryController => Get.find<CategoryController>();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// تنسيق تاريخ الإنشاء بشكل مقروء
  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'غير محدد';
    }
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$year/$month/$day  •  $hour:$minute';
  }

  /// نافذة موحدة لإضافة قسم جديد أو تعديل قسم حالي
  Future<void> _showCategoryFormDialog({CategoryModel? category}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _CategoryFormDialog(
          category: category,
          categoryController: _categoryController,
        );
      },
    );
  }

  /// رسالة تأكيد الحذف قبل تنفيذ طلب DELETE
  Future<void> _showDeleteConfirmDialog(CategoryModel category) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFDC2626),
                size: 28,
              ),
              SizedBox(width: 10),
              Text(
                'تأكيد الحذف',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF334155),
                    height: 1.6,
                  ),
              children: [
                const TextSpan(text: 'هل أنت متأكد من رغبتك في حذف القسم '),
                TextSpan(
                  text: '"${category.name}"',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const TextSpan(text: '؟ لا يمكن التراجع عن هذا الإجراء.'),
              ],
            ),
          ),
          actions: [
            Obx(() {
              final submitting = _categoryController.isSubmitting.value;
              return TextButton(
                onPressed:
                    submitting ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('إلغاء'),
              );
            }),
            Obx(() {
              final submitting = _categoryController.isSubmitting.value;
              return FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                ),
                onPressed: submitting
                    ? null
                    : () async {
                        final success = await _categoryController
                            .deleteCategory(category);
                        if (success && dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                        }
                      },
                child: submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('نعم، حذف'),
              );
            }),
          ],
        );
      },
    );
  }

  /// تأكيد تسجيل الخروج
  Future<void> _showLogoutDialog() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'تسجيل الخروج',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text('هل تريد تسجيل الخروج من حسابك الحالي؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('تسجيل الخروج'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await _authController.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'إدارة الأقسام',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            Obx(() {
              final email = _authController.currentUserEmail.value;
              if (email.isEmpty) {
                return const SizedBox.shrink();
              }
              return Text(
                email,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.normal,
                ),
              );
            }),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () =>
                _categoryController.fetchCategories(isRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث القائمة',
          ),
          IconButton(
            onPressed: _showLogoutDialog,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'تسجيل الخروج',
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط الإحصاء والبحث العلوي
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) =>
                      _categoryController.searchQuery.value = value,
                  decoration: InputDecoration(
                    hintText: 'ابحث عن قسم...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: Obx(() {
                      if (_categoryController.searchQuery.value.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _categoryController.searchQuery.value = '';
                        },
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'مسح البحث',
                      );
                    }),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Obx(() {
                  final total = _categoryController.categories.length;
                  final shown = _categoryController.filteredCategories.length;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'إجمالي الأقسام: $total',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_categoryController.searchQuery.value.isNotEmpty)
                        Text(
                          'نتائج البحث: $shown',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  );
                }),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // محتوى الشاشة المدار بالكامل عبر Obx
          Expanded(
            child: Obx(() {
              // 1. حالة التحميل (Loading State)
              if (_categoryController.isLoading.value) {
                return const LoadingWidget(message: 'جارٍ تحميل الأقسام...');
              }

              // 2. حالة الخطأ (Error State)
              final error = _categoryController.errorMessage.value;
              if (error != null && _categoryController.categories.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () =>
                      _categoryController.fetchCategories(isRefresh: true),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: constraints.maxHeight,
                          child: AppErrorWidget(
                            message: error,
                            onRetry: () =>
                                _categoryController.fetchCategories(),
                          ),
                        ),
                      );
                    },
                  ),
                );
              }

              // 3. الحالة الفارغة (Empty State)
              final items = _categoryController.filteredCategories;
              if (items.isEmpty) {
                final isFiltering =
                    _categoryController.searchQuery.value.trim().isNotEmpty;
                return RefreshIndicator(
                  onRefresh: () =>
                      _categoryController.fetchCategories(isRefresh: true),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: constraints.maxHeight,
                          child: EmptyWidget(
                            icon: isFiltering
                                ? Icons.search_off_rounded
                                : Icons.category_outlined,
                            title: isFiltering
                                ? 'لا توجد نتائج مطابقة'
                                : 'لا توجد أقسام حالياً',
                            subtitle: isFiltering
                                ? 'جرّب البحث باسم آخر أو امسح مربع البحث.'
                                : 'ابدأ بإضافة أول قسم بالضغط على الزر أدناه أو اسحب للأسفل للتحديث.',
                            actionLabel:
                                isFiltering ? 'مسح البحث' : 'إضافة قسم جديد',
                            onAction: isFiltering
                                ? () {
                                    _searchController.clear();
                                    _categoryController.searchQuery.value = '';
                                  }
                                : () => _showCategoryFormDialog(),
                          ),
                        ),
                      );
                    },
                  ),
                );
              }

              // 4. حالة عرض البيانات (Success State) مع Pull-to-Refresh
              return RefreshIndicator(
                onRefresh: () =>
                    _categoryController.fetchCategories(isRefresh: true),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final category = items[index];
                    return _CategoryCard(
                      category: category,
                      formattedDate: _formatDate(category.createAt),
                      onEdit: () => _showCategoryFormDialog(category: category),
                      onDelete: () => _showDeleteConfirmDialog(category),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryFormDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'إضافة قسم',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

/// نافذة إضافة وتعديل القسم مع إدارة آمنة لدورة حياة TextEditingController.
class _CategoryFormDialog extends StatefulWidget {
  const _CategoryFormDialog({
    required this.categoryController,
    this.category,
  });

  final CategoryController categoryController;
  final CategoryModel? category;

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final bool success = _isEdit
        ? await widget.categoryController.updateCategory(
            widget.category!,
            _nameController.text,
          )
        : await widget.categoryController.addCategory(_nameController.text);

    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _isEdit ? Icons.edit_rounded : Icons.add_box_rounded,
              color: primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            _isEdit ? 'تعديل القسم' : 'إضافة قسم جديد',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _nameController,
          autofocus: true,
          maxLength: 100,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          validator: widget.categoryController.validateCategoryName,
          decoration: const InputDecoration(
            labelText: 'اسم القسم',
            hintText: 'مثال: الإلكترونيات',
            prefixIcon: Icon(Icons.label_outline_rounded),
          ),
        ),
      ),
      actions: [
        Obx(() {
          final submitting = widget.categoryController.isSubmitting.value;
          return TextButton(
            onPressed: submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          );
        }),
        Obx(() {
          final submitting = widget.categoryController.isSubmitting.value;
          return FilledButton(
            onPressed: submitting ? null : _submit,
            child: submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(_isEdit ? 'حفظ التعديل' : 'إضافة'),
          );
        }),
      ],
    );
  }
}

/// بطاقة عرض القسم المفردة بتصميم متناسق.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.formattedDate,
    required this.onEdit,
    required this.onDelete,
  });

  final CategoryModel category;
  final String formattedDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.folder_copy_outlined,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#${category.id}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        formattedDate,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              color: const Color(0xFF2563EB),
              tooltip: 'تعديل',
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              color: const Color(0xFFDC2626),
              tooltip: 'حذف',
            ),
          ],
        ),
      ),
    );
  }
}
