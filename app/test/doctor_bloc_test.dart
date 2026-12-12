import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/doctor/domain/entities/doctor_entities.dart';
import 'package:yirfo_health_queue/features/doctor/domain/usecases/doctor_use_cases.dart';
import 'package:yirfo_health_queue/features/doctor/presentation/bloc/doctor_bloc.dart';

class MockDoctorUseCases extends Mock implements DoctorUseCases {}

void main() {
  late MockDoctorUseCases useCases;

  setUp(() => useCases = MockDoctorUseCases());

  blocTest<DoctorBloc, DoctorState>(
    'loads the connected doctor day and server summary',
    setUp: () {
      when(() => useCases.getToday()).thenAnswer(
        (_) async => const Success(
          DoctorDay(
            day: '2030-04-12',
            summary: DoctorDaySummary(toSee: 1, seen: 2, absent: 0),
            items: [
              DoctorDayItem(
                type: 'APPOINTMENT',
                id: 'appointment-1',
                patientName: 'Aïcha Ouedraogo',
                source: 'APPOINTMENT',
                status: 'BOOKED',
                time: '09:30',
              ),
            ],
          ),
        ),
      );
    },
    build: () => DoctorBloc(useCases),
    act: (bloc) => bloc.add(const DoctorTodayRequested()),
    expect: () => [
      isA<DoctorState>().having(
        (state) => state.todayStatus,
        'status',
        DoctorRequestStatus.loading,
      ),
      isA<DoctorState>()
          .having(
            (state) => state.todayStatus,
            'status',
            DoctorRequestStatus.success,
          )
          .having((state) => state.day?.summary.toSee, 'patients to see', 1)
          .having(
            (state) => state.day?.items.single.patientName,
            'patient',
            'Aïcha Ouedraogo',
          ),
    ],
  );

  blocTest<DoctorBloc, DoctorState>(
    'keeps the list in a retryable failure state',
    setUp: () {
      when(() => useCases.getToday()).thenAnswer(
        (_) async => const Failed(
          Failure(
            message: 'Compte médecin non associé.',
            code: 'DOCTOR_PROFILE_MISSING',
          ),
        ),
      );
    },
    build: () => DoctorBloc(useCases),
    act: (bloc) => bloc.add(const DoctorTodayRequested()),
    expect: () => [
      isA<DoctorState>().having(
        (state) => state.todayStatus,
        'status',
        DoctorRequestStatus.loading,
      ),
      isA<DoctorState>()
          .having(
            (state) => state.todayStatus,
            'status',
            DoctorRequestStatus.failure,
          )
          .having(
            (state) => state.error,
            'error',
            'Compte médecin non associé.',
          ),
    ],
  );
}
