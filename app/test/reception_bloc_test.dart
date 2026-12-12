import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/reception/domain/entities/reception_entities.dart';
import 'package:yirfo_health_queue/features/reception/domain/usecases/reception_use_cases.dart';
import 'package:yirfo_health_queue/features/reception/presentation/bloc/reception_bloc.dart';

class MockReceptionUseCases extends Mock implements ReceptionUseCases {}

void main() {
  late MockReceptionUseCases useCases;

  setUp(() => useCases = MockReceptionUseCases());

  blocTest<ReceptionBloc, ReceptionState>(
    'loads only the clinic queue, its metrics, and assigned doctors',
    setUp: () {
      when(() => useCases.getQueue('clinic-1')).thenAnswer(
        (_) async => const Success(
          ReceptionQueue(
            stats: ReceptionQueueStats(
              day: '2030-04-12',
              waiting: 1,
              inProgress: 1,
              doneToday: 2,
              longestWaitingMinutes: 8,
              avgConsultationMinutes: 10,
              queuePaused: false,
            ),
            called: [
              ReceptionQueueEntry(
                id: 'ticket-1',
                number: 2,
                status: 'CALLED',
                source: 'APP',
                patientName: 'Aïcha',
                waitingMinutes: 4,
              ),
            ],
            waiting: [],
            doctors: [ReceptionDoctor(id: 'doctor-1', name: 'Dr Awa')],
          ),
        ),
      );
    },
    build: () => ReceptionBloc(useCases),
    act: (bloc) => bloc.add(const ReceptionQueueRequested('clinic-1')),
    expect: () => [
      isA<ReceptionState>().having(
        (state) => state.queueStatus,
        'status',
        ReceptionRequestStatus.loading,
      ),
      isA<ReceptionState>()
          .having(
            (state) => state.queueStatus,
            'status',
            ReceptionRequestStatus.success,
          )
          .having((state) => state.queue?.stats.waiting, 'waiting count', 1)
          .having(
            (state) => state.queue?.called.single.patientName,
            'called patient',
            'Aïcha',
          )
          .having(
            (state) => state.queue?.doctors.single.name,
            'assigned doctors',
            'Dr Awa',
          ),
    ],
  );

  blocTest<ReceptionBloc, ReceptionState>(
    'shows a retryable queue error',
    setUp: () {
      when(() => useCases.getQueue('clinic-1')).thenAnswer(
        (_) async =>
            const Failed(Failure(message: 'Cette file n’est pas disponible.')),
      );
    },
    build: () => ReceptionBloc(useCases),
    act: (bloc) => bloc.add(const ReceptionQueueRequested('clinic-1')),
    expect: () => [
      isA<ReceptionState>().having(
        (state) => state.queueStatus,
        'status',
        ReceptionRequestStatus.loading,
      ),
      isA<ReceptionState>()
          .having(
            (state) => state.queueStatus,
            'status',
            ReceptionRequestStatus.failure,
          )
          .having(
            (state) => state.queueError,
            'error',
            'Cette file n’est pas disponible.',
          ),
    ],
  );
}
