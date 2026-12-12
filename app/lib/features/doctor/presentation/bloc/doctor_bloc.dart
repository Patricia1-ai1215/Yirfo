import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/doctor_entities.dart';
import '../../domain/usecases/doctor_use_cases.dart';

enum DoctorRequestStatus { idle, loading, success, failure }

sealed class DoctorEvent extends Equatable {
  const DoctorEvent();
  @override
  List<Object?> get props => [];
}

final class DoctorTodayRequested extends DoctorEvent {
  const DoctorTodayRequested();
}

final class DoctorStatusesSubmitted extends DoctorEvent {
  const DoctorStatusesSubmitted(this.changes);
  final List<DoctorStatusChange> changes;
  @override
  List<Object?> get props => [changes];
}

final class DoctorBatchUndoRequested extends DoctorEvent {
  const DoctorBatchUndoRequested(this.batchId);
  final String batchId;
  @override
  List<Object?> get props => [batchId];
}

final class DoctorHistoryRequested extends DoctorEvent {
  const DoctorHistoryRequested({this.range = '30'});
  final String range;
  @override
  List<Object?> get props => [range];
}

class DoctorState extends Equatable {
  const DoctorState({
    this.day,
    this.history,
    this.todayStatus = DoctorRequestStatus.idle,
    this.actionStatus = DoctorRequestStatus.idle,
    this.historyStatus = DoctorRequestStatus.idle,
    this.error,
    this.actionError,
    this.historyError,
    this.lastBatchId,
    this.lastUpdated = 0,
    this.lastFailed = 0,
    this.undoStatus = DoctorRequestStatus.idle,
    this.undoError,
  });

  final DoctorDay? day;
  final DoctorHistory? history;
  final DoctorRequestStatus todayStatus;
  final DoctorRequestStatus actionStatus;
  final DoctorRequestStatus historyStatus;
  final DoctorRequestStatus undoStatus;
  final String? error;
  final String? actionError;
  final String? historyError;
  final String? lastBatchId;
  final int lastUpdated;
  final int lastFailed;
  final String? undoError;

  DoctorState copyWith({
    DoctorDay? day,
    DoctorHistory? history,
    DoctorRequestStatus? todayStatus,
    DoctorRequestStatus? actionStatus,
    DoctorRequestStatus? historyStatus,
    DoctorRequestStatus? undoStatus,
    String? error,
    String? actionError,
    String? historyError,
    String? lastBatchId,
    int? lastUpdated,
    int? lastFailed,
    String? undoError,
    bool clearError = false,
    bool clearActionError = false,
    bool clearHistoryError = false,
    bool clearLastBatchId = false,
    bool clearUndoError = false,
  }) => DoctorState(
    day: day ?? this.day,
    history: history ?? this.history,
    todayStatus: todayStatus ?? this.todayStatus,
    actionStatus: actionStatus ?? this.actionStatus,
    historyStatus: historyStatus ?? this.historyStatus,
    undoStatus: undoStatus ?? this.undoStatus,
    error: clearError ? null : error ?? this.error,
    actionError: clearActionError ? null : actionError ?? this.actionError,
    historyError: clearHistoryError ? null : historyError ?? this.historyError,
    lastBatchId: clearLastBatchId ? null : lastBatchId ?? this.lastBatchId,
    lastUpdated: lastUpdated ?? this.lastUpdated,
    lastFailed: lastFailed ?? this.lastFailed,
    undoError: clearUndoError ? null : undoError ?? this.undoError,
  );

  @override
  List<Object?> get props => [
    day,
    history,
    todayStatus,
    actionStatus,
    historyStatus,
    undoStatus,
    error,
    actionError,
    historyError,
    lastBatchId,
    lastUpdated,
    lastFailed,
    undoError,
  ];
}

class DoctorBloc extends Bloc<DoctorEvent, DoctorState> {
  DoctorBloc(this._useCases) : super(const DoctorState()) {
    on<DoctorTodayRequested>(_onTodayRequested);
    on<DoctorStatusesSubmitted>(_onStatusesSubmitted);
    on<DoctorBatchUndoRequested>(_onUndoRequested);
    on<DoctorHistoryRequested>(_onHistoryRequested);
  }

  final DoctorUseCases _useCases;
  int _todayVersion = 0;

  Future<void> _onTodayRequested(
    DoctorTodayRequested event,
    Emitter<DoctorState> emit,
  ) async {
    final version = ++_todayVersion;
    emit(
      state.copyWith(
        todayStatus: DoctorRequestStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getToday();
    if (version != _todayVersion) return;
    switch (result) {
      case Success<DoctorDay>(:final value):
        emit(
          state.copyWith(day: value, todayStatus: DoctorRequestStatus.success),
        );
      case Failed<DoctorDay>(:final failure):
        emit(
          state.copyWith(
            todayStatus: DoctorRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onStatusesSubmitted(
    DoctorStatusesSubmitted event,
    Emitter<DoctorState> emit,
  ) async {
    if (event.changes.isEmpty ||
        state.actionStatus == DoctorRequestStatus.loading) {
      return;
    }
    emit(
      state.copyWith(
        actionStatus: DoctorRequestStatus.loading,
        clearActionError: true,
        clearLastBatchId: true,
      ),
    );
    final result = await _useCases.updateStatuses(event.changes);
    switch (result) {
      case Success<DoctorBulkResult>(:final value):
        emit(
          state.copyWith(
            actionStatus: DoctorRequestStatus.success,
            lastBatchId: value.batchId.isEmpty ? null : value.batchId,
            lastUpdated: value.updated,
            lastFailed: value.failed,
            actionError: value.failed == 0
                ? null
                : '${value.failed} action(s) n’ont pas pu être appliquée(s).',
          ),
        );
        add(const DoctorTodayRequested());
      case Failed<DoctorBulkResult>(:final failure):
        emit(
          state.copyWith(
            actionStatus: DoctorRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onUndoRequested(
    DoctorBatchUndoRequested event,
    Emitter<DoctorState> emit,
  ) async {
    emit(
      state.copyWith(
        undoStatus: DoctorRequestStatus.loading,
        clearUndoError: true,
      ),
    );
    final result = await _useCases.undoBatch(event.batchId);
    switch (result) {
      case Success<void>():
        emit(
          state.copyWith(
            undoStatus: DoctorRequestStatus.success,
            clearLastBatchId: true,
          ),
        );
        add(const DoctorTodayRequested());
      case Failed<void>(:final failure):
        emit(
          state.copyWith(
            undoStatus: DoctorRequestStatus.failure,
            undoError: failure.message,
          ),
        );
    }
  }

  Future<void> _onHistoryRequested(
    DoctorHistoryRequested event,
    Emitter<DoctorState> emit,
  ) async {
    emit(
      state.copyWith(
        historyStatus: DoctorRequestStatus.loading,
        clearHistoryError: true,
      ),
    );
    final to = _dateOnly(DateTime.now());
    final from = event.range == 'month'
        ? '${to.substring(0, 7)}-01'
        : _dateOnly(
            DateTime.now().subtract(Duration(days: int.parse(event.range) - 1)),
          );
    final result = await _useCases.getHistory(
      from: from,
      to: to,
      range: event.range,
    );
    switch (result) {
      case Success<DoctorHistory>(:final value):
        emit(
          state.copyWith(
            history: value,
            historyStatus: DoctorRequestStatus.success,
          ),
        );
      case Failed<DoctorHistory>(:final failure):
        emit(
          state.copyWith(
            historyStatus: DoctorRequestStatus.failure,
            historyError: failure.message,
          ),
        );
    }
  }
}

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
