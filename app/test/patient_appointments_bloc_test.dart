import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/appointments/domain/entities/appointment_entities.dart';
import 'package:yirfo_health_queue/features/appointments/domain/usecases/patient_appointment_use_cases.dart';
import 'package:yirfo_health_queue/features/appointments/presentation/bloc/patient_appointments_bloc.dart';

class MockPatientAppointmentUseCases extends Mock
    implements PatientAppointmentUseCases {}

void main() {
  late MockPatientAppointmentUseCases useCases;

  setUp(() => useCases = MockPatientAppointmentUseCases());

  blocTest<PatientAppointmentsBloc, PatientAppointmentsState>(
    'loads server-computed slots for the selected clinic date',
    setUp: () {
      when(
        () => useCases.getSlots(
          clinicId: 'clinic-1',
          doctorId: 'doctor-1',
          date: '2030-04-12',
        ),
      ).thenAnswer(
        (_) async => const Success(
          AppointmentSlots(
            doctorId: 'doctor-1',
            date: '2030-04-12',
            slots: [
              AppointmentSlot(
                startTime: '09:00',
                endTime: '09:30',
                available: true,
              ),
            ],
          ),
        ),
      );
    },
    build: () => PatientAppointmentsBloc(useCases),
    act: (bloc) => bloc.add(
      const AppointmentSlotsRequested(
        clinicId: 'clinic-1',
        doctorId: 'doctor-1',
        date: '2030-04-12',
      ),
    ),
    expect: () => [
      isA<PatientAppointmentsState>()
          .having((state) => state.slotsStatus, 'status', RequestStatus.loading)
          .having((state) => state.selectedDate, 'date', '2030-04-12'),
      isA<PatientAppointmentsState>()
          .having((state) => state.slotsStatus, 'status', RequestStatus.success)
          .having((state) => state.slots, 'slots', hasLength(1))
          .having(
            (state) => state.slots.single.startTime,
            'available start time',
            '09:00',
          ),
    ],
  );

  blocTest<PatientAppointmentsBloc, PatientAppointmentsState>(
    'keeps the confirmation page retryable when a slot was just taken',
    setUp: () {
      when(
        () => useCases.bookAppointment(
          doctorId: 'doctor-1',
          date: '2030-04-12',
          startTime: '09:00',
        ),
      ).thenAnswer(
        (_) async => const Failed(
          Failure(
            message: 'Ce créneau vient d’être réservé. Choisissez-en un autre.',
            code: 'SLOT_TAKEN',
          ),
        ),
      );
    },
    build: () => PatientAppointmentsBloc(useCases),
    act: (bloc) => bloc.add(
      const AppointmentBookingRequested(
        doctorId: 'doctor-1',
        date: '2030-04-12',
        startTime: '09:00',
      ),
    ),
    expect: () => [
      isA<PatientAppointmentsState>().having(
        (state) => state.bookingStatus,
        'status',
        RequestStatus.loading,
      ),
      isA<PatientAppointmentsState>()
          .having(
            (state) => state.bookingStatus,
            'status',
            RequestStatus.failure,
          )
          .having(
            (state) => state.bookingError,
            'error',
            'Ce créneau vient d’être réservé. Choisissez-en un autre.',
          ),
    ],
  );
}
