import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/usecases/auth_use_cases.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

final class AppStarted extends AuthEvent {
  const AppStarted();
}

final class LoginSubmitted extends AuthEvent {
  const LoginSubmitted({required this.email, required this.password});
  final String email;
  final String password;
  @override
  List<Object?> get props => [email, password];
}

final class RegistrationSubmitted extends AuthEvent {
  const RegistrationSubmitted({
    required this.name,
    required this.email,
    required this.password,
  });
  final String name;
  final String email;
  final String password;
  @override
  List<Object?> get props => [name, email, password];
}

final class StaffInvitationAcceptanceRequested extends AuthEvent {
  const StaffInvitationAcceptanceRequested(this.token);
  final String token;
  @override
  List<Object?> get props => [token];
}

final class ProfileUpdateSubmitted extends AuthEvent {
  const ProfileUpdateSubmitted({required this.name, required this.phone});
  final String name;
  final String? phone;
  @override
  List<Object?> get props => [name, phone];
}

final class PasswordResetRequested extends AuthEvent {
  const PasswordResetRequested(this.email);
  final String email;
  @override
  List<Object?> get props => [email];
}

final class PasswordResetSubmitted extends AuthEvent {
  const PasswordResetSubmitted({required this.token, required this.password});
  final String token;
  final String password;
  @override
  List<Object?> get props => [token, password];
}

final class ChangePasswordSubmitted extends AuthEvent {
  const ChangePasswordSubmitted({required this.newPassword});
  final String newPassword;
  @override
  List<Object?> get props => [newPassword];
}

final class LogoutRequested extends AuthEvent {
  const LogoutRequested();
}

sealed class AuthState extends Equatable {
  const AuthState();
}

final class AuthInitial extends AuthState {
  const AuthInitial();
  @override
  List<Object?> get props => [];
}

final class AuthLoading extends AuthState {
  const AuthLoading();
  @override
  List<Object?> get props => [];
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.message, this.fieldErrors = const {}});
  final String? message;
  final Map<String, String> fieldErrors;
  @override
  List<Object?> get props => [message, fieldErrors];
}

final class Authenticated extends AuthState {
  const Authenticated(
    this.user, {
    this.actionMessage,
    this.passwordChangeLoading = false,
    this.staffInvitationLoading = false,
    this.staffInvitationError,
    this.staffInvitationAccepted = false,
    this.profileUpdateLoading = false,
  });
  final AppUser user;
  final String? actionMessage;
  final bool passwordChangeLoading;
  final bool staffInvitationLoading;
  final String? staffInvitationError;
  final bool staffInvitationAccepted;
  final bool profileUpdateLoading;
  @override
  List<Object?> get props => [
    user,
    actionMessage,
    passwordChangeLoading,
    staffInvitationLoading,
    staffInvitationError,
    staffInvitationAccepted,
    profileUpdateLoading,
  ];
}

final class PasswordResetSent extends AuthState {
  const PasswordResetSent();
  @override
  List<Object?> get props => [];
}

final class PasswordResetCompleted extends AuthState {
  const PasswordResetCompleted();
  @override
  List<Object?> get props => [];
}

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required RestoreSession restoreSession,
    required SignIn signIn,
    required RegisterPatient registerPatient,
    required AcceptStaffInvitation acceptStaffInvitation,
    required UpdateMyProfile updateMyProfile,
    required RequestPasswordReset requestPasswordReset,
    required ResetPassword resetPassword,
    required ChangePassword changePassword,
    required SignOut signOut,
  }) : _restoreSession = restoreSession,
       _signIn = signIn,
       _registerPatient = registerPatient,
       _acceptStaffInvitation = acceptStaffInvitation,
       _updateMyProfile = updateMyProfile,
       _requestPasswordReset = requestPasswordReset,
       _resetPassword = resetPassword,
       _changePassword = changePassword,
       _signOut = signOut,
       super(const AuthInitial()) {
    on<AppStarted>(_onAppStarted);
    on<LoginSubmitted>(_onLoginSubmitted);
    on<RegistrationSubmitted>(_onRegistrationSubmitted);
    on<StaffInvitationAcceptanceRequested>(
      _onStaffInvitationAcceptanceRequested,
    );
    on<ProfileUpdateSubmitted>(_onProfileUpdateSubmitted);
    on<PasswordResetRequested>(_onPasswordResetRequested);
    on<PasswordResetSubmitted>(_onPasswordResetSubmitted);
    on<ChangePasswordSubmitted>(_onChangePasswordSubmitted);
    on<LogoutRequested>(_onLogoutRequested);
  }

  final RestoreSession _restoreSession;
  final SignIn _signIn;
  final RegisterPatient _registerPatient;
  final AcceptStaffInvitation _acceptStaffInvitation;
  final UpdateMyProfile _updateMyProfile;
  final RequestPasswordReset _requestPasswordReset;
  final ResetPassword _resetPassword;
  final ChangePassword _changePassword;
  final SignOut _signOut;
  String? _temporaryPassword;

  Future<void> _onAppStarted(AppStarted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _restoreSession();
    switch (result) {
      case Success<AppUser?>(:final value):
        if (value?.mustChangePassword == true) {
          // Never persist a plaintext temporary password to resume this flow.
          // Ask the user to sign in again so it can be held in memory only.
          await _signOut();
          emit(
            const AuthUnauthenticated(
              message:
                  'Reconnectez-vous avec votre mot de passe temporaire pour le remplacer.',
            ),
          );
        } else {
          emit(
            value == null ? const AuthUnauthenticated() : Authenticated(value),
          );
        }
      case Failed<AppUser?>(:final failure):
        emit(AuthUnauthenticated(message: failure.message));
    }
  }

  Future<void> _onLoginSubmitted(
    LoginSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _signIn(email: event.email, password: event.password);
    switch (result) {
      case Success<AppUser>(:final value):
        _temporaryPassword = value.mustChangePassword ? event.password : null;
        emit(Authenticated(value));
      case Failed<AppUser>(:final failure):
        _temporaryPassword = null;
        emit(_unauthenticated(failure));
    }
  }

  Future<void> _onRegistrationSubmitted(
    RegistrationSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _registerPatient(
      name: event.name,
      email: event.email,
      password: event.password,
    );
    switch (result) {
      case Success<AppUser>(:final value):
        emit(Authenticated(value));
      case Failed<AppUser>(:final failure):
        emit(_unauthenticated(failure));
    }
  }

  Future<void> _onStaffInvitationAcceptanceRequested(
    StaffInvitationAcceptanceRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! Authenticated || currentState.staffInvitationLoading) {
      return;
    }
    final token = event.token.trim();
    if (token.isEmpty) {
      emit(
        Authenticated(
          currentState.user,
          staffInvitationError: 'Saisissez le code d’invitation.',
        ),
      );
      return;
    }

    emit(Authenticated(currentState.user, staffInvitationLoading: true));
    final result = await _acceptStaffInvitation(token);
    switch (result) {
      case Success<AppUser>(:final value):
        emit(Authenticated(value, staffInvitationAccepted: true));
      case Failed<AppUser>(:final failure):
        emit(
          Authenticated(
            currentState.user,
            staffInvitationError: failure.message,
          ),
        );
    }
  }

  Future<void> _onProfileUpdateSubmitted(
    ProfileUpdateSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! Authenticated || currentState.profileUpdateLoading) {
      return;
    }

    final name = event.name.trim();
    if (name.length < 2) {
      emit(
        Authenticated(
          currentState.user,
          actionMessage: 'Le nom doit contenir au moins deux caractères.',
        ),
      );
      return;
    }

    final phone = event.phone?.trim();
    emit(Authenticated(currentState.user, profileUpdateLoading: true));
    final result = await _updateMyProfile(
      name: name,
      phone: phone == null || phone.isEmpty ? null : phone,
    );
    switch (result) {
      case Success<AppUser>(:final value):
        emit(Authenticated(value, actionMessage: 'Profil enregistré.'));
      case Failed<AppUser>(:final failure):
        emit(Authenticated(currentState.user, actionMessage: failure.message));
    }
  }

  Future<void> _onPasswordResetRequested(
    PasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _requestPasswordReset(event.email);
    switch (result) {
      case Success<void>():
        emit(const PasswordResetSent());
      case Failed<void>(:final failure):
        emit(_unauthenticated(failure));
    }
  }

  Future<void> _onPasswordResetSubmitted(
    PasswordResetSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    if (event.token.trim().isEmpty) {
      emit(
        const AuthUnauthenticated(
          message: 'Le lien de réinitialisation est incomplet ou expiré.',
        ),
      );
      return;
    }
    emit(const AuthLoading());
    final result = await _resetPassword(
      token: event.token.trim(),
      password: event.password,
    );
    switch (result) {
      case Success<void>():
        emit(const PasswordResetCompleted());
      case Failed<void>(:final failure):
        emit(_unauthenticated(failure));
    }
  }

  Future<void> _onChangePasswordSubmitted(
    ChangePasswordSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! Authenticated) return;
    final temporaryPassword = _temporaryPassword;
    if (temporaryPassword == null) {
      emit(
        Authenticated(
          currentState.user,
          actionMessage:
              'Votre mot de passe temporaire a expiré. Reconnectez-vous pour continuer.',
        ),
      );
      return;
    }

    emit(Authenticated(currentState.user, passwordChangeLoading: true));
    final result = await _changePassword(
      currentPassword: temporaryPassword,
      newPassword: event.newPassword,
    );
    switch (result) {
      case Success<void>():
        _temporaryPassword = null;
        emit(
          Authenticated(currentState.user.copyWith(mustChangePassword: false)),
        );
      case Failed<void>(:final failure):
        emit(Authenticated(currentState.user, actionMessage: failure.message));
    }
  }

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    _temporaryPassword = null;
    await _signOut();
    emit(const AuthUnauthenticated());
  }

  AuthUnauthenticated _unauthenticated(Failure failure) => AuthUnauthenticated(
    message: failure.message,
    fieldErrors: failure.fieldErrors,
  );
}
