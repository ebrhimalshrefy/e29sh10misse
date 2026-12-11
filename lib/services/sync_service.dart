import 'package:dio/dio.dart';

import '../core/database/category_local_source.dart';
import '../core/network/api_error_handler.dart';
import '../core/network/dio_client.dart';
import '../models/category_model.dart';
import '../models/local_category.dart';

/// نتيجة تنفيذ عملية المزامنة ثنائية المراحل.
class SyncResult {
  const SyncResult({
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.rolledBackMessages = const [],
    this.errorMessage,
  });

  final int pushedCount;
  final int pulledCount;
  final List<String> rolledBackMessages;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
  bool get hasRollbacks => rolledBackMessages.isNotEmpty;
}

/// محرك المزامنة ثنائي المراحل (Offline-First Sync Engine):
/// - المرحلة 1: دفع العمليات المعلقة (Push Pending) مع معالجة التراجع التلقائي عند أخطاء 4xx.
/// - المرحلة 2: سحب أحدث البيانات من الخادم ودمجها (Pull & Merge) دون الكتابة فوق التعديلات المعلقة.
class SyncService {
  SyncService({
    required CategoryLocalSource localSource,
    required DioClient dioClient,
  })  : _localSource = localSource,
        _dioClient = dioClient;

  final CategoryLocalSource _localSource;
  final DioClient _dioClient;

  static const String _categoriesEndpoint = '/api/Categories';

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  /// تنفيذ المزامنة الكاملة على مرحلتين
  Future<SyncResult> sync() async {
    if (_isSyncing) {
      return const SyncResult();
    }
    _isSyncing = true;

    int pushed = 0;
    int pulled = 0;
    final List<String> rollbacks = [];

    try {
      // ============================================================
      // المرحلة 1: دفع العمليات المعلقة (Push Pending Operations)
      // ============================================================
      final pendingList = await _localSource.getPendingOperations();

      for (final item in pendingList) {
        try {
          switch (item.syncStatus) {
            case SyncStatus.pendingCreate:
              final response = await _dioClient.post<Map<String, dynamic>>(
                _categoriesEndpoint,
                data: CategoryModel.toCreateJson(item.name),
              );
              final data = response.data;
              if (data != null) {
                final serverModel = CategoryModel.fromJson(data);
                await _localSource.upsertCategory(
                  item.copyWith(
                    serverId: serverModel.id,
                    syncStatus: SyncStatus.synced,
                    updatedAt: serverModel.createAt ?? item.updatedAt,
                  ),
                );
                pushed++;
              }
              break;

            case SyncStatus.pendingUpdate:
              if (item.serverId == null) {
                // في حال عدم وجود serverId نعاملها كإنشاء جديد
                final response = await _dioClient.post<Map<String, dynamic>>(
                  _categoriesEndpoint,
                  data: CategoryModel.toCreateJson(item.name),
                );
                final data = response.data;
                if (data != null) {
                  final serverModel = CategoryModel.fromJson(data);
                  await _localSource.upsertCategory(
                    item.copyWith(
                      serverId: serverModel.id,
                      syncStatus: SyncStatus.synced,
                      updatedAt: serverModel.createAt ?? item.updatedAt,
                    ),
                  );
                  pushed++;
                }
              } else {
                await _dioClient.put<dynamic>(
                  '$_categoriesEndpoint/${item.serverId}',
                  data: item.toCategoryModel().toUpdateJson(),
                );
                await _localSource.upsertCategory(
                  item.copyWith(syncStatus: SyncStatus.synced),
                );
                pushed++;
              }
              break;

            case SyncStatus.pendingDelete:
              if (item.serverId != null) {
                await _dioClient.delete<dynamic>(
                  '$_categoriesEndpoint/${item.serverId}',
                );
              }
              await _localSource.deletePermanently(item.localId);
              pushed++;
              break;

            case SyncStatus.synced:
              break;
          }
        } catch (error) {
          final statusCode = _extractHttpStatusCode(error);

          // 401 يعني انتهاء الجلسة: نتوقف عن المزامنة دون مسح العناصر المحلية
          if (statusCode == 401) {
            return SyncResult(
              pushedCount: pushed,
              rolledBackMessages: rollbacks,
              errorMessage: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً.',
            );
          }

          // معالجة التراجع التلقائي لأخطاء الخادم 4xx (عدا 401)
          if (statusCode != null && statusCode >= 400 && statusCode < 500) {
            if (item.syncStatus == SyncStatus.pendingCreate) {
              await _localSource.deletePermanently(item.localId);
              rollbacks.add(
                'تم التراجع عن إضافة "${item.name}" لرفضها من الخادم ($statusCode).',
              );
            } else if (item.syncStatus == SyncStatus.pendingUpdate ||
                item.syncStatus == SyncStatus.pendingDelete) {
              await _localSource.upsertCategory(
                item.copyWith(syncStatus: SyncStatus.synced),
              );
              rollbacks.add(
                'تم التراجع عن تعديل/حذف "${item.name}" واستعادة نسخة الخادم ($statusCode).',
              );
            }
          } else {
            // خطأ شبكة أو خادم 5xx: نحتفظ بالعملية المعلقة وننهي هذه الدورة للمحاولة لاحقاً
            return SyncResult(
              pushedCount: pushed,
              rolledBackMessages: rollbacks,
              errorMessage: ApiErrorHandler.getErrorMessage(error),
            );
          }
        }
      }

      // ============================================================
      // المرحلة 2: سحب أحدث البيانات ودمجها (Pull & Merge)
      // ============================================================
      final response = await _dioClient.get<dynamic>(_categoriesEndpoint);
      final rawList = response.data;

      if (rawList is! List) {
        return SyncResult(
          pushedCount: pushed,
          rolledBackMessages: rollbacks,
          errorMessage: 'صيغة البيانات المستلمة من الخادم غير متوقعة.',
        );
      }

      final serverCategories = rawList
          .whereType<Map>()
          .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      // جمع كافة العناصر المحلية (النشطة + المعلقة) لمنع التكرار وحماية التعديلات المعلقة
      final activeLocal = await _localSource.getAllCategories();
      final stillPending = await _localSource.getPendingOperations();
      final Map<String, LocalCategory> allLocalMap = {
        for (final item in activeLocal) item.localId: item,
        for (final item in stillPending) item.localId: item,
      };

      final Map<int, LocalCategory> localByServerId = {};
      for (final item in allLocalMap.values) {
        if (item.serverId != null) {
          localByServerId[item.serverId!] = item;
        }
      }

      final Set<int> serverIds = serverCategories.map((e) => e.id).toSet();

      // دمج بيانات الخادم مع التخزين المحلي دون الكتابة فوق العناصر ذات الحالات المعلقة
      for (final serverItem in serverCategories) {
        final existing = localByServerId[serverItem.id];
        if (existing != null) {
          if (existing.isPending) {
            // الحفاظ على التعديل المحلي المعلق وعدم استبداله
            continue;
          }
          await _localSource.upsertCategory(
            existing.copyWith(
              name: serverItem.name,
              updatedAt: serverItem.createAt ?? existing.updatedAt,
              syncStatus: SyncStatus.synced,
            ),
          );
          pulled++;
        } else {
          await _localSource.upsertCategory(
            LocalCategory.fromServerModel(serverItem),
          );
          pulled++;
        }
      }

      // إزالة العناصر المتزامنة التي حُذفت من الخادم، مع إبقاء أي عناصر معلقة محلياً
      for (final localItem in allLocalMap.values) {
        if (!localItem.isPending &&
            localItem.serverId != null &&
            !serverIds.contains(localItem.serverId)) {
          await _localSource.deletePermanently(localItem.localId);
        }
      }

      return SyncResult(
        pushedCount: pushed,
        pulledCount: pulled,
        rolledBackMessages: rollbacks,
      );
    } catch (error) {
      return SyncResult(
        pushedCount: pushed,
        pulledCount: pulled,
        rolledBackMessages: rollbacks,
        errorMessage: ApiErrorHandler.getErrorMessage(error),
      );
    } finally {
      _isSyncing = false;
    }
  }

  int? _extractHttpStatusCode(Object error) {
    if (error is DioException) {
      return error.response?.statusCode;
    }
    if (error is ApiException) {
      return error.statusCode;
    }
    return null;
  }
}
