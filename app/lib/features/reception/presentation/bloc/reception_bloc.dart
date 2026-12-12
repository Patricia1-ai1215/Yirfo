import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/reception_entities.dart';
import '../../domain/usecases/reception_use_cases.dart';

enum ReceptionRequestStatus { idle, loading, success, failure }

sealed class ReceptionEvent extends Equatable {
  const ReceptionEvent();
  @override
  List<Object?> get props => [];
}

final class ReceptionQueueRequested extends ReceptionEvent {
  const ReceptionQueueRequested(this.clinicId);
  final String clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class ReceptionCallNextRequested extends ReceptionEvent {
  const ReceptionCallNextRequested({required this.clinicId, this.doctorId});
  final String clinicId;
  final String? doctorId;
  @override
  List<Object?> get props => [clinicId, doctorId];
}

final class ReceptionWalkInRequested extends ReceptionEvent {
  const ReceptionWalkInRequested({
    required this.clinicId,
    required this.fullName,
    this.phone,
  });
  final String clinicId;
  final String fullName;
  final String? phone;
  @override
  List<Object?> get props => [clinicId, fullName, phone];
}

final class ReceptionQueuePauseRequested extends ReceptionEvent {
  const ReceptionQueuePauseRequested({
    required this.clinicId,
    required this.paused,
    this.reason,
  });
  final String clinicId;
  final bool paused;
  final String? reason;
  @override
  List<Object?> get props => [clinicId, paused, reason];
}

final class ReceptionArrivalsRequested extends ReceptionEvent {
  const ReceptionArrivalsRequested(this.clinicId);
  final String clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class ReceptionAppointmentCheckInRequested extends ReceptionEvent {
  const ReceptionAppointmentCheckInRequested({
    required this.clinicId,
    required this.appointmentId,
  });
  final String clinicId;
  final String appointmentId;
  @override
  List<Object?> get props => [clinicId, appointmentId];
}

final class ReceptionQrCheckInRequested extends ReceptionEvent {
  const ReceptionQrCheckInRequested({
    required this.clinicId,
    required this.token,
  });
  final String clinicId;
  final String token;
  @override
  List<Object?> get props => [clinicId, token];
}

class ReceptionState extends Equatable {
  const ReceptionState({
    this.queue,
    this.arrivals = const [],
    this.queueStatus = ReceptionRequestStatus.idle,
    this.arrivalsStatus = ReceptionRequestStatus.idle,
    this.actionStatus = ReceptionRequestStatus.idle,
    this.queueError,
    this.arrivalsError,
    this.actionError,
    this.actionMessage,
    this.lastAction,
  });

  final ReceptionQueue? queue;
  final List<ReceptionAppointment> arrivals;
  final ReceptionRequestStatus queueStatus;
  final ReceptionRequestStatus arrivalsStatus;
  final ReceptionRequestStatus actionStatus;
  final String? queueError;
  final String? arrivalsError;
  final String? actionError;
  final String? actionMessage;
  final String? lastAction;

  ReceptionState copyWith({
    ReceptionQueue? queue,
    List<ReceptionAppointment>? arrivals,
    ReceptionRequestStatus? queueStatus,
    ReceptionRequestStatus? arrivalsStatus,
    ReceptionRequestStatus? actionStatus,
    String? queueError,
    String? arrivalsError,
    String? actionError,
    String? actionMessage,
    String? lastAction,
    bool clearQueueError = false,
    bool clearArrivalsError = false,
    bool clearActionError = false,
    bool clearActionMessage = false,
  }) => ReceptionState(
    queue: queue ?? this.queue,
    arrivals: arrivals ?? this.arrivals,
    queueStatus: queueStatus ?? this.queueStatus,
    arrivalsStatus: arrivalsStatus ?? this.arrivalsStatus,
    actionStatus: actionStatus ?? this.actionStatus,
    queueError: clearQueueError ? null : queueError ?? this.queueError,
    arrivalsError: clearArrivalsError
        ? null
        : arrivalsError ?? this.arrivalsError,
    actionError: clearActionError ? null : actionError ?? this.actionError,
    actionMessage: clearActionMessage
        ? null
        : actionMessage ?? this.actionMessage,
    lastAction: lastAction ?? this.lastAction,
  );

  @override
  List<Object?> get props => [
    queue,
    arrivals,
    queueStatus,
    arrivalsStatus,
    actionStatus,
    queueError,
    arrivalsError,
    actionError,
    actionMessage,
    lastAction,
  ];
}

class ReceptionBloc extends Bloc<ReceptionEvent, ReceptionState> {
  ReceptionBloc(this._useCases) : super(const ReceptionState()) {
    on<ReceptionQueueRequested>(_onQueueRequested);
    on<ReceptionCallNextRequested>(_onCallNext);
    on<ReceptionWalkInRequested>(_onWalkIn);
    on<ReceptionQueuePauseRequested>(_onPause);
    on<ReceptionArrivalsRequested>(_onArrivalsRequested);
    on<ReceptionAppointmentCheckInRequested>(_onAppointmentCheckIn);
    on<ReceptionQrCheckInRequested>(_onQrCheckIn);
  }

  final ReceptionUseCases _useCases;
  int _queueVersion = 0;
  int _arrivalsVersion = 0;

  Future<void> _onQueueRequested(
    ReceptionQueueRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    final version = ++_queueVersion;
    emit(
      state.copyWith(
        queueStatus: ReceptionRequestStatus.loading,
        clearQueueError: true,
      ),
    );
    final result = await _useCases.getQueue(event.clinicId);
    if (version != _queueVersion) return;
    switch (result) {
      case Success<ReceptionQueue>(:final value):
        emit(
          state.copyWith(
            queue: value,
            queueStatus: ReceptionRequestStatus.success,
          ),
        );
      case Failed<ReceptionQueue>(:final failure):
        emit(
          state.copyWith(
            queueStatus: ReceptionRequestStatus.failure,
            queueError: failure.message,
          ),
        );
    }
  }

  Future<void> _onCallNext(
    ReceptionCallNextRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    if (state.actionStatus == ReceptionRequestStatus.loading) return;
    emit(_actionLoading('callNext'));
    final result = await _useCases.callNext(
      clinicId: event.clinicId,
      doctorId: event.doctorId,
    );
    await _completeAction(
      result,
      emit,
      clinicId: event.clinicId,
      action: 'callNext',
      successMessage: 'Le patient suivant a été appelé.',
      refreshArrivals: false,
    );
  }

  Future<void> _onWalkIn(
    ReceptionWalkInRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    if (state.actionStatus == ReceptionRequestStatus.loading) return;
    emit(_actionLoading('walkIn'));
    final result = await _useCases.createWalkIn(
      clinicId: event.clinicId,
      fullName: event.fullName,
      phone: event.phone,
    );
    await _completeAction(
      result,
      emit,
      clinicId: event.clinicId,
      action: 'walkIn',
      successMessage: 'Le ticket a été créé.',
      refreshArrivals: false,
    );
  }

  Future<void> _onPause(
    ReceptionQueuePauseRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    if (state.actionStatus == ReceptionRequestStatus.loading) return;
    emit(_actionLoading('pause'));
    final result = await _useCases.setQueuePause(
      clinicId: event.clinicId,
      paused: event.paused,
      reason: event.reason,
    );
    await _completeAction(
      result,
      emit,
      clinicId: event.clinicId,
      action: 'pause',
      successMessage: event.paused
          ? 'La file est en pause.'
          : 'La file a repris.',
      refreshArrivals: false,
    );
  }

  Future<void> _onArrivalsRequested(
    ReceptionArrivalsRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    final version = ++_arrivalsVersion;
    emit(
      state.copyWith(
        arrivalsStatus: ReceptionRequestStatus.loading,
        clearArrivalsError: true,
      ),
    );
    final result = await _useCases.getArrivals(event.clinicId);
    if (version != _arrivalsVersion) return;
    switch (result) {
      case Success<List<ReceptionAppointment>>(:final value):
        emit(
          state.copyWith(
            arrivals: value,
            arrivalsStatus: ReceptionRequestStatus.success,
          ),
        );
      case Failed<List<ReceptionAppointment>>(:final failure):
        emit(
          state.copyWith(
            arrivalsStatus: ReceptionRequestStatus.failure,
            arrivalsError: failure.message,
          ),
        );
    }
  }

  Future<void> _onAppointmentCheckIn(
    ReceptionAppointmentCheckInRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    if (state.actionStatus == ReceptionRequestStatus.loading) return;
    emit(_actionLoading('appointmentCheckIn'));
    final result = await _useCases.checkInAppointment(
      clinicId: event.clinicId,
      appointmentId: event.appointmentId,
    );
    await _completeAction(
      result,
      emit,
      clinicId: event.clinicId,
      action: 'appointmentCheckIn',
      successMessage: 'Le rendez-vous est enregistré à l’accueil.',
      refreshArrivals: true,
    );
  }

  Future<void> _onQrCheckIn(
    ReceptionQrCheckInRequested event,
    Emitter<ReceptionState> emit,
  ) async {
    if (state.actionStatus == ReceptionRequestStatus.loading) return;
    emit(_actionLoading('qrCheckIn'));
    final result = await _useCases.checkInQr(
      clinicId: event.clinicId,
      token: event.token,
    );
    await _completeAction(
      result,
      emit,
      clinicId: event.clinicId,
      action: 'qrCheckIn',
      successMessage: 'Le QR code a été validé.',
      refreshArrivals: true,
    );
  }

  ReceptionState _actionLoading(String action) => state.copyWith(
    actionStatus: ReceptionRequestStatus.loading,
    lastAction: action,
    clearActionError: true,
    clearActionMessage: true,
  );

  Future<void> _completeAction(
    Result<void> result,
    Emitter<ReceptionState> emit, {
    required String clinicId,
    required String action,
    required String successMessage,
    required bool refreshArrivals,
  }) async {
    switch (result) {
      case Success<void>():
        emit(
          state.copyWith(
            actionStatus: ReceptionRequestStatus.success,
            actionMessage: successMessage,
          ),
        );
        add(ReceptionQueueRequested(clinicId));
        if (refreshArrivals) add(ReceptionArrivalsRequested(clinicId));
      case Failed<void>(:final failure):
        emit(
          state.copyWith(
            actionStatus: ReceptionRequestStatus.failure,
            actionError: failure.message,
            lastAction: action,
          ),
        );
    }
  }
}
