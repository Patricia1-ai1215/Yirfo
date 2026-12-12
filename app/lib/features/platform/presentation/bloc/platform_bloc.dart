import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/platform_entities.dart';
import '../../domain/usecases/platform_use_cases.dart';

enum PlatformRequestStatus { idle, loading, success, failure }

sealed class PlatformEvent extends Equatable {
  const PlatformEvent();
  @override
  List<Object?> get props => [];
}

final class PlatformOverviewRequested extends PlatformEvent {
  const PlatformOverviewRequested();
}

final class PlatformClinicsRequested extends PlatformEvent {
  const PlatformClinicsRequested({this.query, this.status});
  final String? query;
  final String? status;
  @override
  List<Object?> get props => [query, status];
}

final class PlatformClinicRequested extends PlatformEvent {
  const PlatformClinicRequested(this.clinicId);
  final String clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class PlatformClinicCreationRequested extends PlatformEvent {
  const PlatformClinicCreationRequested({
    required this.name,
    required this.city,
    required this.address,
    this.phone,
    required this.adminName,
    required this.adminEmail,
    this.logoBytes,
    this.logoContentType,
  });
  final String name;
  final String city;
  final String address;
  final String? phone;
  final String adminName;
  final String adminEmail;
  final Uint8List? logoBytes;
  final String? logoContentType;
  @override
  List<Object?> get props => [
    name,
    city,
    address,
    phone,
    adminName,
    adminEmail,
    logoBytes,
    logoContentType,
  ];
}

final class PlatformClinicStatusRequested extends PlatformEvent {
  const PlatformClinicStatusRequested({
    required this.clinicId,
    required this.status,
    this.reason,
  });
  final String clinicId;
  final String status;
  final String? reason;
  @override
  List<Object?> get props => [clinicId, status, reason];
}

final class PlatformClinicLogoUploadRequested extends PlatformEvent {
  const PlatformClinicLogoUploadRequested({
    required this.clinicId,
    required this.bytes,
    required this.contentType,
  });

  final String clinicId;
  final Uint8List bytes;
  final String contentType;

  @override
  List<Object?> get props => [clinicId, bytes, contentType];
}

final class PlatformAuditRequested extends PlatformEvent {
  const PlatformAuditRequested({this.action});
  final String? action;
  @override
  List<Object?> get props => [action];
}

final class PlatformCreationResultConsumed extends PlatformEvent {
  const PlatformCreationResultConsumed();
}

class PlatformState extends Equatable {
  const PlatformState({
    this.overview,
    this.clinics = const [],
    this.clinic,
    this.auditEntries = const [],
    this.creation,
    this.overviewStatus = PlatformRequestStatus.idle,
    this.clinicsStatus = PlatformRequestStatus.idle,
    this.clinicStatus = PlatformRequestStatus.idle,
    this.auditStatus = PlatformRequestStatus.idle,
    this.actionStatus = PlatformRequestStatus.idle,
    this.logoUploadStatus = PlatformRequestStatus.idle,
    this.error,
    this.logoUploadError,
    this.actionMessage,
    this.lastAction,
  });

  final PlatformStats? overview;
  final List<PlatformClinic> clinics;
  final PlatformClinic? clinic;
  final List<PlatformAuditEntry> auditEntries;
  final PlatformClinicCreation? creation;
  final PlatformRequestStatus overviewStatus;
  final PlatformRequestStatus clinicsStatus;
  final PlatformRequestStatus clinicStatus;
  final PlatformRequestStatus auditStatus;
  final PlatformRequestStatus actionStatus;
  final PlatformRequestStatus logoUploadStatus;
  final String? error;
  final String? logoUploadError;
  final String? actionMessage;
  final String? lastAction;

  PlatformState copyWith({
    PlatformStats? overview,
    List<PlatformClinic>? clinics,
    PlatformClinic? clinic,
    List<PlatformAuditEntry>? auditEntries,
    PlatformClinicCreation? creation,
    PlatformRequestStatus? overviewStatus,
    PlatformRequestStatus? clinicsStatus,
    PlatformRequestStatus? clinicStatus,
    PlatformRequestStatus? auditStatus,
    PlatformRequestStatus? actionStatus,
    PlatformRequestStatus? logoUploadStatus,
    String? error,
    String? logoUploadError,
    String? actionMessage,
    String? lastAction,
    bool clearClinic = false,
    bool clearCreation = false,
    bool clearError = false,
    bool clearLogoUploadError = false,
    bool clearActionMessage = false,
  }) => PlatformState(
    overview: overview ?? this.overview,
    clinics: clinics ?? this.clinics,
    clinic: clearClinic ? null : clinic ?? this.clinic,
    auditEntries: auditEntries ?? this.auditEntries,
    creation: clearCreation ? null : creation ?? this.creation,
    overviewStatus: overviewStatus ?? this.overviewStatus,
    clinicsStatus: clinicsStatus ?? this.clinicsStatus,
    clinicStatus: clinicStatus ?? this.clinicStatus,
    auditStatus: auditStatus ?? this.auditStatus,
    actionStatus: actionStatus ?? this.actionStatus,
    logoUploadStatus: logoUploadStatus ?? this.logoUploadStatus,
    error: clearError ? null : error ?? this.error,
    logoUploadError: clearLogoUploadError
        ? null
        : logoUploadError ?? this.logoUploadError,
    actionMessage: clearActionMessage
        ? null
        : actionMessage ?? this.actionMessage,
    lastAction: lastAction ?? this.lastAction,
  );

  @override
  List<Object?> get props => [
    overview,
    clinics,
    clinic,
    auditEntries,
    creation,
    overviewStatus,
    clinicsStatus,
    clinicStatus,
    auditStatus,
    actionStatus,
    logoUploadStatus,
    error,
    logoUploadError,
    actionMessage,
    lastAction,
  ];
}

class PlatformBloc extends Bloc<PlatformEvent, PlatformState> {
  PlatformBloc(this._useCases) : super(const PlatformState()) {
    on<PlatformOverviewRequested>(_onOverview);
    on<PlatformClinicsRequested>(_onClinics);
    on<PlatformClinicRequested>(_onClinic);
    on<PlatformClinicCreationRequested>(_onCreateClinic);
    on<PlatformClinicLogoUploadRequested>(_onUploadClinicLogo);
    on<PlatformClinicStatusRequested>(_onClinicStatus);
    on<PlatformAuditRequested>(_onAudit);
    on<PlatformCreationResultConsumed>(
      (event, emit) => emit(state.copyWith(clearCreation: true)),
    );
  }

  final PlatformUseCases _useCases;
  int _clinicListVersion = 0;

  Future<void> _onOverview(
    PlatformOverviewRequested event,
    Emitter<PlatformState> emit,
  ) async {
    emit(
      state.copyWith(
        overviewStatus: PlatformRequestStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getStats();
    switch (result) {
      case Success<PlatformStats>(:final value):
        emit(
          state.copyWith(
            overview: value,
            overviewStatus: PlatformRequestStatus.success,
          ),
        );
      case Failed<PlatformStats>(:final failure):
        emit(
          state.copyWith(
            overviewStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onClinics(
    PlatformClinicsRequested event,
    Emitter<PlatformState> emit,
  ) async {
    final version = ++_clinicListVersion;
    emit(
      state.copyWith(
        clinicsStatus: PlatformRequestStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getClinics(
      query: event.query,
      status: event.status,
    );
    if (version != _clinicListVersion) return;
    switch (result) {
      case Success<List<PlatformClinic>>(:final value):
        emit(
          state.copyWith(
            clinics: value,
            clinicsStatus: PlatformRequestStatus.success,
          ),
        );
      case Failed<List<PlatformClinic>>(:final failure):
        emit(
          state.copyWith(
            clinicsStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onClinic(
    PlatformClinicRequested event,
    Emitter<PlatformState> emit,
  ) async {
    emit(
      state.copyWith(
        clinicStatus: PlatformRequestStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getClinic(event.clinicId);
    switch (result) {
      case Success<PlatformClinic>(:final value):
        emit(
          state.copyWith(
            clinic: value,
            clinicStatus: PlatformRequestStatus.success,
          ),
        );
      case Failed<PlatformClinic>(:final failure):
        emit(
          state.copyWith(
            clinicStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onCreateClinic(
    PlatformClinicCreationRequested event,
    Emitter<PlatformState> emit,
  ) async {
    if (state.actionStatus == PlatformRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: PlatformRequestStatus.loading,
        clearError: true,
        clearActionMessage: true,
        clearCreation: true,
        logoUploadStatus: PlatformRequestStatus.idle,
        clearLogoUploadError: true,
        lastAction: 'createClinic',
      ),
    );
    final result = await _useCases.createClinic(
      name: event.name,
      city: event.city,
      address: event.address,
      phone: event.phone,
      adminName: event.adminName,
      adminEmail: event.adminEmail,
    );
    switch (result) {
      case Success<PlatformClinicCreation>(:final value):
        emit(
          state.copyWith(
            creation: value,
            actionStatus: PlatformRequestStatus.success,
            actionMessage: 'La clinique a été créée.',
          ),
        );
        add(const PlatformOverviewRequested());
        add(const PlatformClinicsRequested());
        if (event.logoBytes != null && event.logoContentType != null) {
          add(
            PlatformClinicLogoUploadRequested(
              clinicId: value.clinic.id,
              bytes: event.logoBytes!,
              contentType: event.logoContentType!,
            ),
          );
        }
      case Failed<PlatformClinicCreation>(:final failure):
        emit(
          state.copyWith(
            actionStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onUploadClinicLogo(
    PlatformClinicLogoUploadRequested event,
    Emitter<PlatformState> emit,
  ) async {
    emit(
      state.copyWith(
        logoUploadStatus: PlatformRequestStatus.loading,
        clearLogoUploadError: true,
        lastAction: 'uploadClinicLogo',
      ),
    );
    final result = await _useCases.uploadClinicLogo(
      clinicId: event.clinicId,
      bytes: event.bytes,
      contentType: event.contentType,
    );
    switch (result) {
      case Success<void>():
        emit(state.copyWith(logoUploadStatus: PlatformRequestStatus.success));
        add(const PlatformClinicsRequested());
        add(PlatformClinicRequested(event.clinicId));
      case Failed<void>(:final failure):
        emit(
          state.copyWith(
            logoUploadStatus: PlatformRequestStatus.failure,
            logoUploadError: failure.message,
          ),
        );
    }
  }

  Future<void> _onClinicStatus(
    PlatformClinicStatusRequested event,
    Emitter<PlatformState> emit,
  ) async {
    if (state.actionStatus == PlatformRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: PlatformRequestStatus.loading,
        clearError: true,
        clearActionMessage: true,
        lastAction: event.status,
      ),
    );
    final result = await _useCases.setClinicStatus(
      clinicId: event.clinicId,
      status: event.status,
      reason: event.reason,
    );
    switch (result) {
      case Success<PlatformClinic>():
        emit(
          state.copyWith(
            actionStatus: PlatformRequestStatus.success,
            actionMessage: switch (event.status) {
              'ACTIVE' => 'La clinique a été approuvée.',
              'SUSPENDED' => 'La clinique a été suspendue.',
              _ => 'La clinique a été réactivée.',
            },
          ),
        );
        add(const PlatformOverviewRequested());
        add(
          PlatformClinicsRequested(
            status: event.status == 'ACTIVE' ? 'ACTIVE' : null,
          ),
        );
        add(PlatformClinicRequested(event.clinicId));
      case Failed<PlatformClinic>(:final failure):
        emit(
          state.copyWith(
            actionStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }

  Future<void> _onAudit(
    PlatformAuditRequested event,
    Emitter<PlatformState> emit,
  ) async {
    emit(
      state.copyWith(
        auditStatus: PlatformRequestStatus.loading,
        clearError: true,
      ),
    );
    final result = await _useCases.getAuditLogs(action: event.action);
    switch (result) {
      case Success<List<PlatformAuditEntry>>(:final value):
        emit(
          state.copyWith(
            auditEntries: value,
            auditStatus: PlatformRequestStatus.success,
          ),
        );
      case Failed<List<PlatformAuditEntry>>(:final failure):
        emit(
          state.copyWith(
            auditStatus: PlatformRequestStatus.failure,
            error: failure.message,
          ),
        );
    }
  }
}
