import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';

class ApiClient {
  ApiClient(TokenStorage tokenStorage)
    : dio = Dio(
        BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
          headers: const {'Accept': 'application/json'},
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokenStorage.readAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final statusCode = error.response?.statusCode;
          if (statusCode != 401 ||
              request.extra['authRetry'] == true ||
              _isAuthEndpoint(request.path)) {
            handler.next(error);
            return;
          }

          final accessToken = await _refreshAccessToken(tokenStorage);
          if (accessToken == null) {
            handler.next(error);
            return;
          }

          request
            ..headers['Authorization'] = 'Bearer $accessToken'
            ..extra['authRetry'] = true;
          try {
            handler.resolve(await dio.fetch<dynamic>(request));
          } on DioException catch (retryError) {
            handler.next(retryError);
          }
        },
      ),
    );
  }

  final Dio dio;
  Future<String?>? _refreshing;

  bool _isAuthEndpoint(String path) => const {
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
    '/auth/logout',
    '/auth/forgot-password',
    '/auth/reset-password',
  }.contains(path);

  Future<String?> _refreshAccessToken(TokenStorage tokenStorage) {
    final activeRefresh = _refreshing;
    if (activeRefresh != null) return activeRefresh;
    final refresh = _refreshAccessTokenOnce(tokenStorage);
    _refreshing = refresh;
    return refresh.whenComplete(() => _refreshing = null);
  }

  Future<String?> _refreshAccessTokenOnce(TokenStorage tokenStorage) async {
    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null) {
      await tokenStorage.clear();
      return null;
    }
    final refreshClient = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: const {'Accept': 'application/json'},
      ),
    );
    try {
      final response = await refreshClient.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final accessToken = response.data?['accessToken']?.toString();
      final rotatedRefreshToken = response.data?['refreshToken']?.toString();
      if (accessToken == null || rotatedRefreshToken == null) {
        await tokenStorage.clear();
        return null;
      }
      await tokenStorage.save(
        accessToken: accessToken,
        refreshToken: rotatedRefreshToken,
      );
      return accessToken;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await tokenStorage.clear();
      }
      return null;
    } finally {
      refreshClient.close();
    }
  }
}
