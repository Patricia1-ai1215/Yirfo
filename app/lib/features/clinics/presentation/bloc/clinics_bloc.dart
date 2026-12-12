import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/clinic.dart';
import '../../domain/usecases/get_clinics.dart';

sealed class ClinicsEvent extends Equatable {
  const ClinicsEvent();
  @override
  List<Object?> get props => [];
}

final class ClinicsRequested extends ClinicsEvent {
  const ClinicsRequested({this.query = ''});
  final String query;
  @override
  List<Object?> get props => [query];
}

final class ClinicSearchChanged extends ClinicsEvent {
  const ClinicSearchChanged(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

final class ClinicsNextPageRequested extends ClinicsEvent {
  const ClinicsNextPageRequested();
}

final class ClinicByCodeRequested extends ClinicsEvent {
  const ClinicByCodeRequested(this.code);
  final String code;
  @override
  List<Object?> get props => [code];
}

sealed class ClinicsState extends Equatable {
  const ClinicsState();
}

final class ClinicsInitial extends ClinicsState {
  const ClinicsInitial();
  @override
  List<Object?> get props => [];
}

final class ClinicsLoading extends ClinicsState {
  const ClinicsLoading({this.previous = const [], this.query = ''});
  final List<Clinic> previous;
  final String query;
  @override
  List<Object?> get props => [previous, query];
}

final class ClinicsLoaded extends ClinicsState {
  const ClinicsLoaded({
    required this.clinics,
    required this.query,
    required this.page,
    required this.pages,
    this.loadingMore = false,
  });

  final List<Clinic> clinics;
  final String query;
  final int page;
  final int pages;
  final bool loadingMore;

  bool get hasMore => page < pages;

  @override
  List<Object?> get props => [clinics, query, page, pages, loadingMore];
}

final class ClinicsFailure extends ClinicsState {
  const ClinicsFailure({
    required this.message,
    this.previous = const [],
    this.query = '',
  });
  final String message;
  final List<Clinic> previous;
  final String query;
  @override
  List<Object?> get props => [message, previous, query];
}

final class ClinicByCodeLoading extends ClinicsState {
  const ClinicByCodeLoading();
  @override
  List<Object?> get props => [];
}

final class ClinicByCodeLoaded extends ClinicsState {
  const ClinicByCodeLoaded(this.clinic);
  final Clinic clinic;
  @override
  List<Object?> get props => [clinic];
}

final class ClinicByCodeFailure extends ClinicsState {
  const ClinicByCodeFailure(this.message, {this.code});
  final String message;
  final String? code;
  @override
  List<Object?> get props => [message, code];
}

class ClinicsBloc extends Bloc<ClinicsEvent, ClinicsState> {
  ClinicsBloc(this._getClinics) : super(const ClinicsInitial()) {
    on<ClinicsRequested>(_onRequested);
    on<ClinicSearchChanged>(_onSearchChanged);
    on<ClinicsNextPageRequested>(_onNextPageRequested);
    on<ClinicByCodeRequested>(_onByCodeRequested);
  }

  final GetClinics _getClinics;
  Timer? _debounce;
  int _requestVersion = 0;
  int _codeRequestVersion = 0;

  Future<void> _onByCodeRequested(
    ClinicByCodeRequested event,
    Emitter<ClinicsState> emit,
  ) async {
    final version = ++_codeRequestVersion;
    emit(const ClinicByCodeLoading());
    final result = await _getClinics.byCode(event.code);
    if (version != _codeRequestVersion) return;
    switch (result) {
      case Success<Clinic>(:final value):
        emit(ClinicByCodeLoaded(value));
      case Failed<Clinic>(:final failure):
        emit(ClinicByCodeFailure(failure.message, code: failure.code));
    }
  }

  Future<void> _onRequested(
    ClinicsRequested event,
    Emitter<ClinicsState> emit,
  ) async {
    final requestVersion = ++_requestVersion;
    final previous = state is ClinicsLoaded
        ? (state as ClinicsLoaded).clinics
        : const <Clinic>[];
    emit(ClinicsLoading(previous: previous, query: event.query));
    final result = await _getClinics(query: event.query, page: 1);
    if (requestVersion != _requestVersion) return;
    switch (result) {
      case Success<ClinicPage>(:final value):
        emit(
          ClinicsLoaded(
            clinics: value.items,
            query: event.query,
            page: value.page,
            pages: value.pages,
          ),
        );
      case Failed<ClinicPage>(:final failure):
        emit(
          ClinicsFailure(
            message: failure.message,
            previous: previous,
            query: event.query,
          ),
        );
    }
  }

  void _onSearchChanged(ClinicSearchChanged event, Emitter<ClinicsState> emit) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => add(ClinicsRequested(query: event.query)),
    );
  }

  Future<void> _onNextPageRequested(
    ClinicsNextPageRequested event,
    Emitter<ClinicsState> emit,
  ) async {
    final current = state;
    if (current is! ClinicsLoaded || !current.hasMore || current.loadingMore) {
      return;
    }
    emit(
      ClinicsLoaded(
        clinics: current.clinics,
        query: current.query,
        page: current.page,
        pages: current.pages,
        loadingMore: true,
      ),
    );
    final result = await _getClinics(
      query: current.query,
      page: current.page + 1,
    );
    switch (result) {
      case Success<ClinicPage>(:final value):
        emit(
          ClinicsLoaded(
            clinics: [...current.clinics, ...value.items],
            query: current.query,
            page: value.page,
            pages: value.pages,
          ),
        );
      case Failed<ClinicPage>(:final failure):
        emit(
          ClinicsFailure(
            message: failure.message,
            previous: current.clinics,
            query: current.query,
          ),
        );
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
