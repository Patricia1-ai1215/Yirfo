import 'package:dio/dio.dart';

import '../../../../core/storage/token_storage.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio, this._tokenStorage);

  final Dio _dio;
  final TokenStorage _tokenStorage;

  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return _saveSession(response.data!);
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/register',
      data: {'name': name, 'email': email, 'password': password},
    );
    return _saveSession(response.data!);
  }

  Future<Map<String, dynamic>> acceptStaffInvitation(String token) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/clinics/staff-invitations/accept',
      data: {'token': token},
    );
    final data = response.data?['data'];
    final user = data is Map<String, dynamic> ? data['user'] : null;
    if (user is! Map<String, dynamic>) {
      throw const FormatException('Réponse d’invitation invalide.');
    }
    return user;
  }

  Future<Map<String, dynamic>> updateMyProfile({
    required String name,
    required String? phone,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/auth/me',
      data: {'name': name, 'phone': phone},
    );
    final user = response.data?['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException('Réponse de profil invalide.');
    }
    return user;
  }

  Future<Map<String, dynamic>?> currentUser() async {
    final token = await _tokenStorage.readAccessToken();
    if (token == null) return null;
    try {
      return await _fetchCurrentUser();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await clearSession();
        return null;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> _fetchCurrentUser() async {
    final response = await _dio.get<Map<String, dynamic>>('/auth/me');
    final user = response.data?['user'];
    return user is Map<String, dynamic> ? user : null;
  }

  Future<void> clearSession() => _tokenStorage.clear();

  Future<void> requestPasswordReset(String email) async {
    await _dio.post<void>('/auth/forgot-password', data: {'email': email});
  }

  Future<void> resetPassword({
    required String token,
    required String password,
  }) async {
    await _dio.post<void>(
      '/auth/reset-password',
      data: {'token': token, 'password': password},
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    await _dio.post<void>(
      '/auth/change-password',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'refreshToken': ?refreshToken,
      },
    );
  }

  Future<void> signOut() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    try {
      await _dio.post<void>(
        '/auth/logout',
        data: {'refreshToken': refreshToken},
      );
    } on DioException {
      // Local logout must still complete while offline.
    } finally {
      await _tokenStorage.clear();
    }
  }

  Future<Map<String, dynamic>> _saveSession(
    Map<String, dynamic> response,
  ) async {
    final accessToken = response['accessToken']?.toString();
    final refreshToken = response['refreshToken']?.toString();
    final user = response['user'];
    if (accessToken == null ||
        refreshToken == null ||
        user is! Map<String, dynamic>) {
      throw const FormatException('Réponse de connexion invalide.');
    }
    await _tokenStorage.save(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    return user;
  }
}
