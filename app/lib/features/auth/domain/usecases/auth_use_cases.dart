import '../../../../core/result/result.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

class RestoreSession {
  const RestoreSession(this._repository);
  final AuthRepository _repository;

  Future<Result<AppUser?>> call() => _repository.restoreSession();
}

class SignIn {
  const SignIn(this._repository);
  final AuthRepository _repository;

  Future<Result<AppUser>> call({
    required String email,
    required String password,
  }) => _repository.signIn(email: email, password: password);
}

class RegisterPatient {
  const RegisterPatient(this._repository);
  final AuthRepository _repository;

  Future<Result<AppUser>> call({
    required String name,
    required String email,
    required String password,
  }) => _repository.register(name: name, email: email, password: password);
}

class AcceptStaffInvitation {
  const AcceptStaffInvitation(this._repository);
  final AuthRepository _repository;

  Future<Result<AppUser>> call(String token) =>
      _repository.acceptStaffInvitation(token);
}

class UpdateMyProfile {
  const UpdateMyProfile(this._repository);
  final AuthRepository _repository;

  Future<Result<AppUser>> call({
    required String name,
    required String? phone,
  }) => _repository.updateMyProfile(name: name, phone: phone);
}

class RequestPasswordReset {
  const RequestPasswordReset(this._repository);
  final AuthRepository _repository;

  Future<Result<void>> call(String email) =>
      _repository.requestPasswordReset(email);
}

class ResetPassword {
  const ResetPassword(this._repository);
  final AuthRepository _repository;

  Future<Result<void>> call({
    required String token,
    required String password,
  }) => _repository.resetPassword(token: token, password: password);
}

class ChangePassword {
  const ChangePassword(this._repository);
  final AuthRepository _repository;

  Future<Result<void>> call({
    required String currentPassword,
    required String newPassword,
  }) => _repository.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );
}

class SignOut {
  const SignOut(this._repository);
  final AuthRepository _repository;

  Future<void> call() => _repository.signOut();
}
