import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'dio_client.dart';

/// خدمة مراقبة حالة الشبكة بالزمن الحقيقي عبر الدمج بين:
/// 1. connectivity_plus لاكتشاف تغيرات الواجهة (Wi-Fi / Mobile / None).
/// 2. فحص HTTP HEAD فعلي ضد الخادم للتأكد من الوصول الحقيقي للـ API.
class NetworkService extends GetxService {
  NetworkService({
    Connectivity? connectivity,
    Dio? probeDio,
    String targetUrl = DioClient.defaultBaseUrl,
    Future<bool> Function()? customHeadProbe,
  })  : _connectivity = connectivity ?? Connectivity(),
        _targetUrl = targetUrl,
        _customHeadProbe = customHeadProbe,
        _probeDio = probeDio ??
            Dio(
              BaseOptions(
                baseUrl: targetUrl,
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 5),
                sendTimeout: const Duration(seconds: 5),
                validateStatus: (status) => status != null && status < 500,
              ),
            );

  final Connectivity _connectivity;
  final Dio _probeDio;
  final String _targetUrl;
  final Future<bool> Function()? _customHeadProbe;

  /// الحالة التفاعلية لاتصال الإنترنت الفعلي بالـ API
  final RxBool isOnline = true.obs;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isChecking = false;

  /// تهيئة الخدمة وبدء الاستماع لتغيرات الاتصال
  Future<NetworkService> init() async {
    await checkConnection();
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _handleConnectivityChange(results);
    });
    return this;
  }

  Future<void> _handleConnectivityChange(
    List<ConnectivityResult> results,
  ) async {
    final hasTransport =
        results.isNotEmpty && !results.every((r) => r == ConnectivityResult.none);
    if (!hasTransport) {
      isOnline.value = false;
      return;
    }
    await checkConnection();
  }

  /// فحص الاتصال الفعلي عبر connectivity_plus متبوعاً بطلب HTTP HEAD حقيقي
  Future<bool> checkConnection() async {
    if (_isChecking) {
      return isOnline.value;
    }
    _isChecking = true;

    try {
      if (_customHeadProbe != null) {
        final ok = await _customHeadProbe();
        isOnline.value = ok;
        return ok;
      }

      final results = await _connectivity.checkConnectivity();
      final hasTransport = results.isNotEmpty &&
          !results.every((r) => r == ConnectivityResult.none);
      if (!hasTransport) {
        isOnline.value = false;
        return false;
      }

      final ok = await _performHeadRequest();
      isOnline.value = ok;
      return ok;
    } catch (_) {
      isOnline.value = false;
      return false;
    } finally {
      _isChecking = false;
    }
  }

  Future<bool> _performHeadRequest() async {
    try {
      final response = await _probeDio.head<dynamic>(_targetUrl);
      return response.statusCode != null && response.statusCode! < 500;
    } on DioException catch (e) {
      // إذا وصل رد HTTP من الخادم (مثل 404/405 على الجذر) فهذا يعني أن الخادم متاح والشبكة تعمل
      if (e.type == DioExceptionType.badResponse &&
          e.response?.statusCode != null &&
          e.response!.statusCode! < 500) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }
}
