import 'package:get_storage/get_storage.dart';

/// خدمة تخزين بيانات الجلسة والتوكن محلياً باستخدام GetStorage.
class TokenStorageService {
  TokenStorageService({GetStorage? storage})
      : _storage = storage ?? GetStorage();

  final GetStorage _storage;

  // مفاتيح التخزين المعتمدة حسب متطلبات المشروع
  static const String _accessTokenKey = 'accessToken';
  static const String _refreshTokenKey = 'refreshToken';
  static const String _userEmailKey = 'userEmail';

  /// استرجاع Access Token المحفوظ
  String? get accessToken => _storage.read<String>(_accessTokenKey);

  /// استرجاع Refresh Token المحفوظ
  String? get refreshToken => _storage.read<String>(_refreshTokenKey);

  /// استرجاع البريد الإلكتروني للمستخدم
  String? get userEmail => _storage.read<String>(_userEmailKey);

  /// التحقق مما إذا كان المستخدم يملك توكن دخول صالحاً محفوظاً
  bool get hasValidToken {
    final token = accessToken;
    return token != null && token.trim().isNotEmpty;
  }

  /// حفظ Access Token
  Future<void> saveAccessToken(String token) async {
    await _storage.write(_accessTokenKey, token);
  }

  /// حفظ Refresh Token
  Future<void> saveRefreshToken(String token) async {
    await _storage.write(_refreshTokenKey, token);
  }

  /// حفظ البريد الإلكتروني للمستخدم
  Future<void> saveUserEmail(String email) async {
    await _storage.write(_userEmailKey, email);
  }

  /// حفظ بيانات الجلسة كاملة دفعة واحدة
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? userEmail,
  }) async {
    await _storage.write(_accessTokenKey, accessToken);
    await _storage.write(_refreshTokenKey, refreshToken);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      await _storage.write(_userEmailKey, userEmail.trim());
    }
  }

  /// حذف Access Token
  Future<void> deleteAccessToken() async {
    await _storage.remove(_accessTokenKey);
  }

  /// حذف Refresh Token
  Future<void> deleteRefreshToken() async {
    await _storage.remove(_refreshTokenKey);
  }

  /// حذف البريد الإلكتروني
  Future<void> deleteUserEmail() async {
    await _storage.remove(_userEmailKey);
  }

  /// مسح جميع بيانات المصادقة عند تسجيل الخروج أو انتهاء الجلسة
  Future<void> clearAll() async {
    await _storage.remove(_accessTokenKey);
    await _storage.remove(_refreshTokenKey);
    await _storage.remove(_userEmailKey);
  }
}
