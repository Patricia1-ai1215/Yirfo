import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/patient_ticket.dart';
import '../../domain/usecases/patient_ticket_use_cases.dart';

enum PatientTicketStatus { idle, loading, success, failure }

enum PatientTicketWatchStatus { inactive, connecting, active, reconnecting }

sealed class PatientTicketEvent extends Equatable {
  const PatientTicketEvent();
  @override
  List<Object?> get props => [];
}

final class PatientTicketRequested extends PatientTicketEvent {
  const PatientTicketRequested({this.clinicId});
  final String? clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class PatientTicketActivationRequested extends PatientTicketEvent {
  const PatientTicketActivationRequested(this.clinicId);
  final String clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class PatientTicketCancellationRequested extends PatientTicketEvent {
  const PatientTicketCancellationRequested({this.clinicId});
  final String? clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class PatientTicketUpdatesStarted extends PatientTicketEvent {
  const PatientTicketUpdatesStarted({this.clinicId});
  final String? clinicId;

  @override
  List<Object?> get props => [clinicId];
}

final class PatientTicketUpdatesStopped extends PatientTicketEvent {
  const PatientTicketUpdatesStopped();
}

final class _PatientTicketWatchUpdateReceived extends PatientTicketEvent {
  const _PatientTicketWatchUpdateReceived(this.result, this.watchVersion);

  final Result<PatientTicket> result;
  final int watchVersion;

  @override
  List<Object?> get props => [result, watchVersion];
}

class PatientTicketState extends Equatable {
  const PatientTicketState({
    this.ticket,
    this.requestStatus = PatientTicketStatus.idle,
    this.actionStatus = PatientTicketStatus.idle,
    this.watchStatus = PatientTicketWatchStatus.inactive,
    this.error,
    this.errorCode,
    this.actionMessage,
  });

  final PatientTicket? ticket;
  final PatientTicketStatus requestStatus;
  final PatientTicketStatus actionStatus;
  final PatientTicketWatchStatus watchStatus;
  final String? error;
  final String? errorCode;
  final String? actionMessage;

  PatientTicketState copyWith({
    PatientTicket? ticket,
    PatientTicketStatus? requestStatus,
    PatientTicketStatus? actionStatus,
    PatientTicketWatchStatus? watchStatus,
    String? error,
    String? errorCode,
    String? actionMessage,
    bool clearTicket = false,
    bool clearError = false,
    bool clearActionMessage = false,
  }) => PatientTicketState(
    ticket: clearTicket ? null : ticket ?? this.ticket,
    requestStatus: requestStatus ?? this.requestStatus,
    actionStatus: actionStatus ?? this.actionStatus,
    watchStatus: watchStatus ?? this.watchStatus,
    error: clearError ? null : error ?? this.error,
    errorCode: clearError ? null : errorCode ?? this.errorCode,
    actionMessage: clearActionMessage
        ? null
        : actionMessage ?? this.actionMessage,
  );

  @override
  List<Object?> get props => [
    ticket,
    requestStatus,
    actionStatus,
    watchStatus,
    error,
    errorCode,
    actionMessage,
  ];
}

class PatientTicketBloc extends Bloc<PatientTicketEvent, PatientTicketState> {
  PatientTicketBloc(this._useCases) : super(const PatientTicketState()) {
    on<PatientTicketRequested>(_onRequested);
    on<PatientTicketActivationRequested>(_onActivationRequested);
    on<PatientTicketCancellationRequested>(_onCancellationRequested);
    on<PatientTicketUpdatesStarted>(_onUpdatesStarted);
    on<PatientTicketUpdatesStopped>(_onUpdatesStopped);
    on<_PatientTicketWatchUpdateReceived>(_onWatchUpdateReceived);
  }

  final PatientTicketUseCases _useCases;
  int _requestVersion = 0;
  int _watchVersion = 0;
  StreamSubscription<Result<PatientTicket>>? _updatesSubscription;

  Future<void> _onUpdatesStarted(
    PatientTicketUpdatesStarted event,
    Emitter<PatientTicketState> emit,
  ) async {
    final watchVersion = ++_watchVersion;
    final previousSubscription = _updatesSubscription;
    _updatesSubscription = null;
    await previousSubscription?.cancel();
    if (watchVersion != _watchVersion) return;

    emit(
      state.copyWith(
        watchStatus: PatientTicketWatchStatus.connecting,
        clearError: true,
      ),
    );
    _updatesSubscription = _useCases
        .watchActive(clinicId: event.clinicId)
        .listen(
          (result) =>
              add(_PatientTicketWatchUpdateReceived(result, watchVersion)),
          onError: (Object error) => _addWatchFailure(watchVersion),
          onDone: () => _addWatchFailure(watchVersion),
        );
  }

  Future<void> _onUpdatesStopped(
    PatientTicketUpdatesStopped event,
    Emitter<PatientTicketState> emit,
  ) async {
    ++_watchVersion;
    final subscription = _updatesSubscription;
    _updatesSubscription = null;
    await subscription?.cancel();
    emit(
      state.copyWith(
        watchStatus: PatientTicketWatchStatus.inactive,
        clearError: true,
      ),
    );
  }

  Future<void> _onWatchUpdateReceived(
    _PatientTicketWatchUpdateReceived event,
    Emitter<PatientTicketState> emit,
  ) async {
    if (event.watchVersion != _watchVersion) return;
    switch (event.result) {
      case Success<PatientTicket>(:final value):
        emit(
          state.copyWith(
            ticket: value,
            requestStatus: PatientTicketStatus.success,
            watchStatus: PatientTicketWatchStatus.active,
            clearError: true,
          ),
        );
      case Failed<PatientTicket>(:final failure):
        if (failure.code == 'NO_ACTIVE_TICKET') {
          ++_watchVersion;
          final subscription = _updatesSubscription;
          _updatesSubscription = null;
          await subscription?.cancel();
          emit(
            state.copyWith(
              clearTicket: true,
              requestStatus: PatientTicketStatus.failure,
              watchStatus: PatientTicketWatchStatus.inactive,
              error: failure.message,
              errorCode: failure.code,
            ),
          );
        } else {
          emit(
            state.copyWith(
              watchStatus: PatientTicketWatchStatus.reconnecting,
              error: failure.message,
              errorCode: failure.code,
            ),
          );
        }
    }
  }

  void _addWatchFailure(int watchVersion) {
    if (watchVersion == _watchVersion && !isClosed) {
      add(
        _PatientTicketWatchUpdateReceived(
          const Failed(
            Failure(
              message:
                  'Le suivi est momentanément interrompu. Nouvelle tentative en cours.',
              code: 'STREAM_DISCONNECTED',
            ),
          ),
          watchVersion,
        ),
      );
    }
  }

  Future<void> _onRequested(
    PatientTicketRequested event,
    Emitter<PatientTicketState> emit,
  ) async {
    final version = ++_requestVersion;
    emit(
      state.copyWith(
        requestStatus: PatientTicketStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getActive(clinicId: event.clinicId);
    if (version != _requestVersion) return;
    switch (result) {
      case Success<PatientTicket>(:final value):
        emit(
          state.copyWith(
            ticket: value,
            requestStatus: PatientTicketStatus.success,
          ),
        );
      case Failed<PatientTicket>(:final failure):
        emit(
          state.copyWith(
            requestStatus: PatientTicketStatus.failure,
            error: failure.message,
            errorCode: failure.code,
          ),
        );
    }
  }

  Future<void> _onActivationRequested(
    PatientTicketActivationRequested event,
    Emitter<PatientTicketState> emit,
  ) async {
    if (event.clinicId.isEmpty ||
        state.actionStatus == PatientTicketStatus.loading) {
      emit(
        state.copyWith(
          error: 'Sélectionnez une clinique avant de créer un ticket.',
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        actionStatus: PatientTicketStatus.loading,
        clearError: true,
        clearActionMessage: true,
      ),
    );
    final result = await _useCases.activate(event.clinicId);
    switch (result) {
      case Success<PatientTicket>(:final value):
        emit(
          state.copyWith(
            ticket: value,
            requestStatus: PatientTicketStatus.success,
            actionStatus: PatientTicketStatus.success,
            actionMessage: 'Votre ticket est activé.',
          ),
        );
      case Failed<PatientTicket>(:final failure):
        emit(
          state.copyWith(
            actionStatus: PatientTicketStatus.failure,
            error: failure.message,
            errorCode: failure.code,
          ),
        );
    }
  }

  Future<void> _onCancellationRequested(
    PatientTicketCancellationRequested event,
    Emitter<PatientTicketState> emit,
  ) async {
    if (state.actionStatus == PatientTicketStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: PatientTicketStatus.loading,
        clearError: true,
        clearActionMessage: true,
      ),
    );
    final result = await _useCases.cancel(clinicId: event.clinicId);
    switch (result) {
      case Success<void>():
        ++_requestVersion;
        emit(
          state.copyWith(
            clearTicket: true,
            requestStatus: PatientTicketStatus.idle,
            actionStatus: PatientTicketStatus.success,
            actionMessage: 'Votre ticket a été annulé.',
          ),
        );
      case Failed<void>(:final failure):
        emit(
          state.copyWith(
            actionStatus: PatientTicketStatus.failure,
            error: failure.message,
            errorCode: failure.code,
          ),
        );
    }
  }

  @override
  Future<void> close() async {
    ++_watchVersion;
    await _updatesSubscription?.cancel();
    return super.close();
  }
}
