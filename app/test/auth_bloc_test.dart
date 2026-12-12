import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/auth/domain/entities/app_user.dart';
import 'package:yirfo_health_queue/features/auth/domain/usecases/auth_use_cases.dart';
import 'package:yirfo_health_queue/features/auth/presentation/bloc/auth_bloc.dart';

class MockRestoreSession extends Mock implements RestoreSession {}

class MockSignIn extends Mock implements SignIn {}

class MockRegisterPatient extends Mock implements RegisterPatient {}

class MockAcceptStaffInvitation extends Mock implements AcceptStaffInvitation {}

class MockUpdateMyProfile extends Mock implements UpdateMyProfile {}

class MockRequestPasswordReset extends Mock implements RequestPasswordReset {}

class MockResetPassword extends Mock implements ResetPassword {}

class MockChangePassword extends Mock implements ChangePassword {}

class MockSignOut extends Mock implements SignOut {}

void main() {
  late MockRestoreSession restoreSession;
  late MockSignIn signIn;
  late MockRegisterPatient registerPatient;
  late MockAcceptStaffInvitation acceptStaffInvitation;
  late MockUpdateMyProfile updateMyProfile;
  late MockRequestPasswordReset requestPasswordReset;
  late MockResetPassword resetPassword;
  late MockChangePassword changePassword;
  late MockSignOut signOut;

  const patient = AppUser(
    id: 'patient-1',
    name: 'Aïcha Ouedraogo',
    email: 'aicha@example.bf',
    role: 'PATIENT',
  );

  setUp(() {
    restoreSession = MockRestoreSession();
    signIn = MockSignIn();
    registerPatient = MockRegisterPatient();
    acceptStaffInvitation = MockAcceptStaffInvitation();
    updateMyProfile = MockUpdateMyProfile();
    requestPasswordReset = MockRequestPasswordReset();
    resetPassword = MockResetPassword();
    changePassword = MockChangePassword();
    signOut = MockSignOut();
  });

  AuthBloc buildBloc() => AuthBloc(
    restoreSession: restoreSession,
    signIn: signIn,
    registerPatient: registerPatient,
    acceptStaffInvitation: acceptStaffInvitation,
    updateMyProfile: updateMyProfile,
    requestPasswordReset: requestPasswordReset,
    resetPassword: resetPassword,
    changePassword: changePassword,
    signOut: signOut,
  );

  blocTest<AuthBloc, AuthState>(
    'restores an existing authenticated session',
    setUp: () {
      when(
        () => restoreSession(),
      ).thenAnswer((_) async => const Success<AppUser?>(patient));
    },
    build: buildBloc,
    act: (bloc) => bloc.add(const AppStarted()),
    expect: () => [const AuthLoading(), const Authenticated(patient)],
  );

  blocTest<AuthBloc, AuthState>(
    'shows a server authentication failure without exposing credentials',
    setUp: () {
      when(
        () => signIn(email: 'aicha@example.bf', password: 'wrongpass'),
      ).thenAnswer(
        (_) async => const Failed<AppUser>(
          Failure(message: 'E-mail ou mot de passe incorrect.'),
        ),
      );
    },
    build: buildBloc,
    act: (bloc) => bloc.add(
      const LoginSubmitted(email: 'aicha@example.bf', password: 'wrongpass'),
    ),
    expect: () => [
      const AuthLoading(),
      const AuthUnauthenticated(message: 'E-mail ou mot de passe incorrect.'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'updates the signed-in user profile through the profile use case',
    setUp: () {
      when(
        () => updateMyProfile(name: 'Aïcha Traoré', phone: '+22670123456'),
      ).thenAnswer(
        (_) async => const Success<AppUser>(
          AppUser(
            id: 'patient-1',
            name: 'Aïcha Traoré',
            email: 'aicha@example.bf',
            role: 'PATIENT',
            phone: '+22670123456',
          ),
        ),
      );
    },
    build: buildBloc,
    seed: () => const Authenticated(patient),
    act: (bloc) => bloc.add(
      const ProfileUpdateSubmitted(name: 'Aïcha Traoré', phone: '+22670123456'),
    ),
    expect: () => [
      const Authenticated(patient, profileUpdateLoading: true),
      const Authenticated(
        AppUser(
          id: 'patient-1',
          name: 'Aïcha Traoré',
          email: 'aicha@example.bf',
          role: 'PATIENT',
          phone: '+22670123456',
        ),
        actionMessage: 'Profil enregistré.',
      ),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'accepts a staff invitation without leaving the authenticated route while loading',
    setUp: () {
      when(
        () => restoreSession(),
      ).thenAnswer((_) async => const Success<AppUser?>(patient));
      when(() => acceptStaffInvitation('one-time-token')).thenAnswer(
        (_) async => const Success<AppUser>(
          AppUser(
            id: 'patient-1',
            name: 'Aïcha Ouedraogo',
            email: 'aicha@example.bf',
            role: 'RECEPTIONIST',
            clinicId: 'clinic-1',
          ),
        ),
      );
    },
    build: buildBloc,
    act: (bloc) async {
      bloc.add(const AppStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const StaffInvitationAcceptanceRequested('one-time-token'));
    },
    expect: () => [
      const AuthLoading(),
      const Authenticated(patient),
      const Authenticated(patient, staffInvitationLoading: true),
      const Authenticated(
        AppUser(
          id: 'patient-1',
          name: 'Aïcha Ouedraogo',
          email: 'aicha@example.bf',
          role: 'RECEPTIONIST',
          clinicId: 'clinic-1',
        ),
        staffInvitationAccepted: true,
      ),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'completes a password reset with the link token',
    setUp: () {
      when(
        () => resetPassword(
          token: 'a-long-one-time-reset-token',
          password: 'newpass123',
        ),
      ).thenAnswer((_) async => const Success<void>(null));
    },
    build: buildBloc,
    act: (bloc) => bloc.add(
      const PasswordResetSubmitted(
        token: 'a-long-one-time-reset-token',
        password: 'newpass123',
      ),
    ),
    expect: () => [const AuthLoading(), const PasswordResetCompleted()],
  );

  blocTest<AuthBloc, AuthState>(
    'changes a temporary password and clears the forced-change flag',
    setUp: () {
      when(
        () => signIn(email: 'staff@example.bf', password: 'temporary123'),
      ).thenAnswer(
        (_) async => const Success<AppUser>(
          AppUser(
            id: 'staff-1',
            name: 'Staff User',
            email: 'staff@example.bf',
            role: 'RECEPTIONIST',
            mustChangePassword: true,
          ),
        ),
      );
      when(
        () => changePassword(
          currentPassword: 'temporary123',
          newPassword: 'personal-password-123',
        ),
      ).thenAnswer((_) async => const Success<void>(null));
    },
    build: buildBloc,
    act: (bloc) async {
      bloc.add(
        const LoginSubmitted(
          email: 'staff@example.bf',
          password: 'temporary123',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        const ChangePasswordSubmitted(newPassword: 'personal-password-123'),
      );
    },
    expect: () => [
      const AuthLoading(),
      const Authenticated(
        AppUser(
          id: 'staff-1',
          name: 'Staff User',
          email: 'staff@example.bf',
          role: 'RECEPTIONIST',
          mustChangePassword: true,
        ),
      ),
      const Authenticated(
        AppUser(
          id: 'staff-1',
          name: 'Staff User',
          email: 'staff@example.bf',
          role: 'RECEPTIONIST',
          mustChangePassword: true,
        ),
        passwordChangeLoading: true,
      ),
      const Authenticated(
        AppUser(
          id: 'staff-1',
          name: 'Staff User',
          email: 'staff@example.bf',
          role: 'RECEPTIONIST',
          mustChangePassword: false,
        ),
      ),
    ],
  );
}
