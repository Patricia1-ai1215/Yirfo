import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/admin/domain/entities/admin_entities.dart';
import 'package:yirfo_health_queue/features/admin/domain/usecases/admin_use_cases.dart';
import 'package:yirfo_health_queue/features/admin/presentation/bloc/admin_bloc.dart';

class MockAdminUseCases extends Mock implements AdminUseCases {}

void main() {
  late MockAdminUseCases useCases;

  setUp(() => useCases = MockAdminUseCases());

  blocTest<AdminBloc, AdminState>(
    'loads clinic-scoped overview metrics',
    setUp: () {
      when(() => useCases.getOverview()).thenAnswer(
        (_) async => const Success(
          AdminOverview(
            doctors: 3,
            staff: 5,
            patientsToday: 18,
            clinicStatus: 'ACTIVE',
            queuePaused: false,
          ),
        ),
      );
    },
    build: () => AdminBloc(useCases),
    act: (bloc) => bloc.add(const AdminOverviewRequested()),
    expect: () => [
      isA<AdminState>().having(
        (state) => state.overviewStatus,
        'status',
        AdminRequestStatus.loading,
      ),
      isA<AdminState>()
          .having(
            (state) => state.overviewStatus,
            'status',
            AdminRequestStatus.success,
          )
          .having(
            (state) => state.overview?.patientsToday,
            'patients today',
            18,
          ),
    ],
  );

  blocTest<AdminBloc, AdminState>(
    'shows retryable overview failures',
    setUp: () {
      when(() => useCases.getOverview()).thenAnswer(
        (_) async =>
            const Failed(Failure(message: 'Aucune donnée de clinique.')),
      );
    },
    build: () => AdminBloc(useCases),
    act: (bloc) => bloc.add(const AdminOverviewRequested()),
    expect: () => [
      isA<AdminState>().having(
        (state) => state.overviewStatus,
        'status',
        AdminRequestStatus.loading,
      ),
      isA<AdminState>()
          .having(
            (state) => state.overviewStatus,
            'status',
            AdminRequestStatus.failure,
          )
          .having(
            (state) => state.overviewError,
            'error',
            'Aucune donnée de clinique.',
          ),
    ],
  );

  blocTest<AdminBloc, AdminState>(
    'keeps a new account temporary password available for one-time display',
    setUp: () {
      when(
        () => useCases.createStaff(
          name: 'Mariam',
          email: 'mariam@example.test',
          role: 'RECEPTIONIST',
          phone: null,
          speciality: null,
        ),
      ).thenAnswer(
        (_) async => const Success(
          CreatedStaffAccount(
            user: AdminStaffMember(
              id: 'user-1',
              name: 'Mariam',
              email: 'mariam@example.test',
              role: 'RECEPTIONIST',
              isActive: true,
              isOwner: false,
            ),
            temporaryPassword: 'one-time-secret',
          ),
        ),
      );
      when(
        () => useCases.getStaff(),
      ).thenAnswer((_) async => const Success<List<AdminStaffMember>>([]));
    },
    build: () => AdminBloc(useCases),
    act: (bloc) => bloc.add(
      const AdminStaffCreationRequested(
        name: 'Mariam',
        email: 'mariam@example.test',
        role: 'RECEPTIONIST',
      ),
    ),
    expect: () => [
      isA<AdminState>().having(
        (state) => state.actionStatus,
        'action status',
        AdminRequestStatus.loading,
      ),
      isA<AdminState>()
          .having(
            (state) => state.actionStatus,
            'action status',
            AdminRequestStatus.success,
          )
          .having(
            (state) => state.createdAccount?.temporaryPassword,
            'temporary password',
            'one-time-secret',
          ),
      isA<AdminState>().having(
        (state) => state.staffStatus,
        'staff refresh',
        AdminRequestStatus.loading,
      ),
      isA<AdminState>().having(
        (state) => state.staffStatus,
        'staff refresh',
        AdminRequestStatus.success,
      ),
    ],
  );

  blocTest<AdminBloc, AdminState>(
    'stores a created invitation for the one-time QR dialog',
    setUp: () {
      when(
        () => useCases.createStaffInvitation(
          email: 'doctor@example.test',
          role: 'DOCTOR',
          speciality: 'Pédiatrie',
        ),
      ).thenAnswer(
        (_) async => Success(
          AdminStaffInvitation(
            email: 'doctor@example.test',
            role: 'DOCTOR',
            token: 'one-time-invitation-token',
            expiresAt: DateTime.utc(2026, 12, 14),
          ),
        ),
      );
    },
    build: () => AdminBloc(useCases),
    act: (bloc) => bloc.add(
      const AdminStaffInvitationCreationRequested(
        email: 'doctor@example.test',
        role: 'DOCTOR',
        speciality: 'Pédiatrie',
      ),
    ),
    expect: () => [
      isA<AdminState>()
          .having(
            (state) => state.actionStatus,
            'action status',
            AdminRequestStatus.loading,
          )
          .having((state) => state.lastAction, 'action', 'inviteStaff'),
      isA<AdminState>()
          .having(
            (state) => state.actionStatus,
            'action status',
            AdminRequestStatus.success,
          )
          .having(
            (state) => state.createdInvitation?.token,
            'one-time token',
            'one-time-invitation-token',
          ),
    ],
  );
}
