import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/tickets/domain/entities/patient_ticket.dart';
import 'package:yirfo_health_queue/features/tickets/domain/usecases/patient_ticket_use_cases.dart';
import 'package:yirfo_health_queue/features/tickets/presentation/bloc/patient_ticket_bloc.dart';

class MockPatientTicketUseCases extends Mock implements PatientTicketUseCases {}

void main() {
  late MockPatientTicketUseCases useCases;
  late StreamController<Result<PatientTicket>> updates;

  setUp(() {
    useCases = MockPatientTicketUseCases();
    updates = StreamController<Result<PatientTicket>>.broadcast(sync: true);
  });

  tearDown(() => updates.close());

  blocTest<PatientTicketBloc, PatientTicketState>(
    'preserves NO_ACTIVE_TICKET so activation can be offered',
    setUp: () {
      when(() => useCases.getActive(clinicId: 'clinic-1')).thenAnswer(
        (_) async => const Failed(
          Failure(
            message: 'Aucun ticket actif n’a été trouvé.',
            code: 'NO_ACTIVE_TICKET',
          ),
        ),
      );
    },
    build: () => PatientTicketBloc(useCases),
    act: (bloc) => bloc.add(const PatientTicketRequested(clinicId: 'clinic-1')),
    expect: () => [
      isA<PatientTicketState>().having(
        (state) => state.requestStatus,
        'request status',
        PatientTicketStatus.loading,
      ),
      isA<PatientTicketState>()
          .having(
            (state) => state.requestStatus,
            'request status',
            PatientTicketStatus.failure,
          )
          .having((state) => state.errorCode, 'error code', 'NO_ACTIVE_TICKET'),
    ],
  );

  blocTest<PatientTicketBloc, PatientTicketState>(
    'applies live position updates and reports a reconnect without losing the ticket',
    setUp: () {
      when(
        () => useCases.watchActive(clinicId: 'clinic-1'),
      ).thenAnswer((_) => updates.stream);
    },
    build: () => PatientTicketBloc(useCases),
    act: (bloc) async {
      const ticket = PatientTicket(
        id: 'ticket-1',
        clinicId: 'clinic-1',
        day: '2026-12-11',
        number: 4,
        status: 'WAITING',
        position: 2,
        ahead: 1,
        estimatedWaitMinutes: 20,
        updatedAt: null,
      );
      bloc.add(const PatientTicketUpdatesStarted(clinicId: 'clinic-1'));
      await Future<void>.delayed(Duration.zero);
      updates.add(const Success(ticket));
      await Future<void>.delayed(Duration.zero);
      updates.add(
        const Failed(
          Failure(message: 'Connexion impossible.', code: 'NETWORK_ERROR'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const PatientTicketUpdatesStopped());
    },
    expect: () => [
      isA<PatientTicketState>().having(
        (state) => state.watchStatus,
        'watch status',
        PatientTicketWatchStatus.connecting,
      ),
      isA<PatientTicketState>()
          .having(
            (state) => state.watchStatus,
            'watch status',
            PatientTicketWatchStatus.active,
          )
          .having((state) => state.ticket?.position, 'position', 2),
      isA<PatientTicketState>()
          .having(
            (state) => state.watchStatus,
            'watch status',
            PatientTicketWatchStatus.reconnecting,
          )
          .having((state) => state.ticket?.position, 'position', 2)
          .having((state) => state.errorCode, 'error code', 'NETWORK_ERROR'),
      isA<PatientTicketState>()
          .having(
            (state) => state.watchStatus,
            'watch status',
            PatientTicketWatchStatus.inactive,
          )
          .having((state) => state.ticket?.position, 'position', 2),
    ],
  );
}
