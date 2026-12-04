import '../core/network/api_error_handler.dart';
import '../core/network/dio_client.dart';

/// نموذج استجابة التوكن العائدة من نقطتي النهاية /login و /refresh.
class AuthTokensModel {
  const AuthTokensModel({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    this.tokenType = 'Bearer',
  });

  factory AuthTokensModel.fromJson(Map<String, dynamic> json) {
    return AuthTokensModel(
      tokenType: json['tokenType']?.toString() ?? 'Bearer',
      accessToken: json['accessToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      expiresIn: (json['expiresIn'] is int)
          ? json['expiresIn'] as int
          : int.tryParse(json['expiresIn']?.toString() ?? '3600') ?? 3600,
    );
  }

  final String tokenType;
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
}

/// مستودع المصادقة المسؤول عن الاتصال المباشر بنقاط نهاية الحسابات في API.
class AuthRepository {
  AuthRepository({required this._dioClient});

  final DioClient _dioClient;

  /// تسجيل حساب جديد عبر POST /register
  Future<void> register({
    required String email,
    required String password,
  }) async {
    await _dioClient.post<dynamic>(
      '/register',
      data: {
        'email': email.trim(),
        'password': password,
      },
    );
  }

  /// تسجيل الدخول عبر POST /login وإرجاع accessToken و refreshToken
  Future<AuthTokensModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/login',
      data: {
        'email': email.trim(),
        'password': password,
      },
    );

    final data = response.data;
    if (data == null || (data['accessToken']?.toString().isEmpty ?? true)) {
      throw const ApiException(
        message: 'لم يتم استلام رمز الدخول من الخادم.',
      );
    }

    return AuthTokensModel.fromJson(data);
  }

  /// تجديد التوكن عبر POST /refresh
  Future<AuthTokensModel> refreshToken({required String refreshToken}) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/refresh',
      data: {
        'refreshToken': refreshToken,
      },
    );

    final data = response.data;
    if (data == null || (data['accessToken']?.toString().isEmpty ?? true)) {
      throw const ApiException(
        message: 'فشل تجديد التوكن من الخادم.',
        isUnauthorized: true,
      );
    }

    return AuthTokensModel.fromJson(data);
  }

  /// جلب بيانات المستخدم الحالي عبر GET /manage/info
  Future<String?> getCurrentUserEmail() async {
    final response = await _dioClient.get<Map<String, dynamic>>('/manage/info');
    return response.data?['email']?.toString();
  }
}
