import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/category_controller.dart';
import '../models/local_category.dart';
import '../widgets/empty_widget.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';

/// الشاشة الرئيسية لإدارة الأقسام بنمط Offline-First
/// (عرض محلي فوري، إضافة، تعديل، حذف بخيارين، بحث، ومزامنة تلقائية ويدوية).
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

  /// تنسيق تاريخ التحديث بشكل مقروء
  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year/$month/$day  •  $hour:$minute';
  }

  /// نافذة موحدة لإضافة قسم جديد أو تعديل قسم حالي
  Future<void> _showCategoryFormDialog({LocalCategory? category}) async {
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

  /// نافذة تأكيد الحذف بخيارين عند وجود القسم على الخادم:
  /// 1. حذف من الهاتف فقط (من التخزين المحلي دون المساس بالخادم).
  /// 2. حذف نهائي (من الهاتف والخادم معاً).
  Future<void> _showDeleteConfirmDialog(LocalCategory category) async {
    final bool hasServerCopy = category.serverId != null;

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
                'خيارات حذف القسم',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF334155),
                        height: 1.6,
                      ),
                  children: [
                    const TextSpan(text: 'اختر طريقة حذف القسم '),
                    TextSpan(
                      text: '"${category.name}"',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const TextSpan(text: ':'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (hasServerCopy) ...[
                _DeleteOptionHint(
                  icon: Icons.phone_android_rounded,
                  color: const Color(0xFF2563EB),
                  title: 'حذف من الهاتف فقط',
                  subtitle: 'يزيل القسم من الكاش المحلي ويبقيه محفوظاً في الخادم.',
                ),
                const SizedBox(height: 8),
                _DeleteOptionHint(
                  icon: Icons.delete_forever_rounded,
                  color: const Color(0xFFDC2626),
                  title: 'حذف نهائي (الهاتف والخادم)',
                  subtitle:
                      'يحذفه من الهاتف فوراً ويحذفه من الخادم عند المزامنة.',
                ),
              ] else
                const Text(
                  'هذا القسم محفوظ محلياً فقط ولم يُرفع إلى الخادم بعد، سيتم حذفه نهائياً من الهاتف.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    height: 1.5,
                  ),
                ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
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
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (hasServerCopy)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.phone_android_rounded, size: 17),
                      onPressed: submitting
                          ? null
                          : () async {
                              final success = await _categoryController
                                  .deleteFromPhoneOnly(category);
                              if (success && dialogContext.mounted) {
                                Navigator.of(dialogContext).pop();
                              }
                            },
                      label: const Text('من الهاتف فقط'),
                    ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                    icon: submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_forever_rounded, size: 18),
                    onPressed: submitting
                        ? null
                        : () async {
                            final success = await _categoryController
                                .deletePermanentlyFromBoth(category);
                            if (success && dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          },
                    label: Text(hasServerCopy ? 'حذف نهائي' : 'نعم، حذف'),
                  ),
                ],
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
          Obx(() {
            final syncing = _categoryController.isSyncing.value;
            final pending = _categoryController.pendingCount.value;
            return IconButton(
              onPressed: syncing
                  ? null
                  : () => _categoryController.syncWithServer(silent: false),
              tooltip: pending > 0
                  ? 'مزامنة ($pending عمليات معلقة)'
                  : 'مزامنة مع الخادم',
              icon: syncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : Badge(
                      isLabelVisible: pending > 0,
                      label: Text('$pending'),
                      backgroundColor: const Color(0xFFD97706),
                      child: const Icon(Icons.sync_rounded),
                    ),
            );
          }),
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
          // شريط الإحصاء والبحث العلوي وحالة المزامنة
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
                  final pending = _categoryController.pendingCount.value;
                  final syncing = _categoryController.isSyncing.value;

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'إجمالي الأقسام: $total',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (syncing)
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'جارٍ المزامنة...',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF1E40AF),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      else if (pending > 0)
                        InkWell(
                          onTap: () => _categoryController.syncWithServer(
                            silent: false,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFFCD34D),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 14,
                                  color: Color(0xFFB45309),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'بانتظار المزامنة: $pending',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF92400E),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (_categoryController.searchQuery.value.isNotEmpty)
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
              // 1. حالة التحميل الأولي (Loading State)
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
                                : 'ابدأ بإضافة أول قسم بالضغط على الزر أدناه أو اسحب للأسفل للمزامنة.',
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
                      formattedDate: _formatDate(category.updatedAt),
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

class _DeleteOptionHint extends StatelessWidget {
  const _DeleteOptionHint({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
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
  final LocalCategory? category;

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

/// بطاقة عرض القسم المفردة مع مؤشر حالة المزامنة.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.formattedDate,
    required this.onEdit,
    required this.onDelete,
  });

  final LocalCategory category;
  final String formattedDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPending = category.isPending;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isPending ? const Color(0xFFFCD34D) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isPending
                    ? const Color(0xFFFEF3C7)
                    : theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isPending
                    ? Icons.cloud_upload_outlined
                    : Icons.folder_copy_outlined,
                color: isPending
                    ? const Color(0xFFD97706)
                    : theme.colorScheme.primary,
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
                          category.serverId != null
                              ? '#${category.serverId}'
                              : 'محلي',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _SyncStatusBadge(syncStatus: category.syncStatus),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.schedule_rounded,
                        size: 13,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          formattedDate,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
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

class _SyncStatusBadge extends StatelessWidget {
  const _SyncStatusBadge({required this.syncStatus});

  final SyncStatus syncStatus;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color bgColor;
    final Color textColor;
    final IconData icon;

    switch (syncStatus) {
      case SyncStatus.synced:
        label = 'متزامن';
        bgColor = const Color(0xFFECFDF5);
        textColor = const Color(0xFF047857);
        icon = Icons.cloud_done_outlined;
        break;
      case SyncStatus.pendingCreate:
        label = 'بانتظار الرفع';
        bgColor = const Color(0xFFFEF3C7);
        textColor = const Color(0xFFB45309);
        icon = Icons.schedule_send_rounded;
        break;
      case SyncStatus.pendingUpdate:
        label = 'بانتظار التحديث';
        bgColor = const Color(0xFFFFEDD5);
        textColor = const Color(0xFFC2410C);
        icon = Icons.edit_notifications_outlined;
        break;
      case SyncStatus.pendingDelete:
        label = 'بانتظار الحذف';
        bgColor = const Color(0xFFFEE2E2);
        textColor = const Color(0xFFB91C1C);
        icon = Icons.delete_sweep_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
