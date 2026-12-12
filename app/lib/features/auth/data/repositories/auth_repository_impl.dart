import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../datasources/auth_remote_data_source.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Future<Result<AppUser?>> restoreSession() async {
    try {
      final json = await _remoteDataSource.currentUser();
      return Success(json == null ? null : AppUser.fromJson(json));
    } on DioException catch (error) {
      await _remoteDataSource.signOut();
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return Success(
        AppUser.fromJson(
          await _remoteDataSource.signIn(email: email, password: password),
        ),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message));
    }
  }

  @override
  Future<Result<AppUser>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      return Success(
        AppUser.fromJson(
          await _remoteDataSource.register(
            name: name,
            email: email,
            password: password,
          ),
        ),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message));
    }
  }

  @override
  Future<Result<AppUser>> acceptStaffInvitation(String token) async {
    try {
      return Success(
        AppUser.fromJson(await _remoteDataSource.acceptStaffInvitation(token)),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message));
    }
  }

  @override
  Future<Result<AppUser>> updateMyProfile({
    required String name,
    required String? phone,
  }) async {
    try {
      return Success(
        AppUser.fromJson(
          await _remoteDataSource.updateMyProfile(name: name, phone: phone),
        ),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message));
    }
  }

  @override
  Future<Result<void>> requestPasswordReset(String email) async {
    try {
      await _remoteDataSource.requestPasswordReset(email);
      return const Success(null);
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Future<Result<void>> resetPassword({
    required String token,
    required String password,
  }) async {
    try {
      await _remoteDataSource.resetPassword(token: token, password: password);
      return const Success(null);
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _remoteDataSource.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return const Success(null);
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Future<void> signOut() => _remoteDataSource.signOut();
}
