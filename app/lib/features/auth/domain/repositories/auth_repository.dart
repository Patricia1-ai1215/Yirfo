import '../../../../core/result/result.dart';
import '../entities/app_user.dart';

abstract interface class AuthRepository {
  Future<Result<AppUser?>> restoreSession();
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  });
  Future<Result<AppUser>> register({
    required String name,
    required String email,
    required String password,
  });
  Future<Result<AppUser>> acceptStaffInvitation(String token);
  Future<Result<AppUser>> updateMyProfile({
    required String name,
    required String? phone,
  });
  Future<Result<void>> requestPasswordReset(String email);
  Future<Result<void>> resetPassword({
    required String token,
    required String password,
  });
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> signOut();
}
