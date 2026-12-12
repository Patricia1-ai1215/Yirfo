import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/admin_entities.dart';
import '../../domain/usecases/admin_use_cases.dart';

enum AdminRequestStatus { idle, loading, success, failure }

sealed class AdminEvent extends Equatable {
  const AdminEvent();
  @override
  List<Object?> get props => [];
}

final class AdminOverviewRequested extends AdminEvent {
  const AdminOverviewRequested();
}

final class AdminStaffRequested extends AdminEvent {
  const AdminStaffRequested();
}

final class AdminStaffCreationRequested extends AdminEvent {
  const AdminStaffCreationRequested({
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.speciality,
  });

  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? speciality;

  @override
  List<Object?> get props => [name, email, role, phone, speciality];
}

final class AdminStaffInvitationCreationRequested extends AdminEvent {
  const AdminStaffInvitationCreationRequested({
    required this.email,
    required this.role,
    this.speciality,
  });

  final String email;
  final String role;
  final String? speciality;

  @override
  List<Object?> get props => [email, role, speciality];
}

final class AdminStaffStatusRequested extends AdminEvent {
  const AdminStaffStatusRequested({
    required this.userId,
    required this.isActive,
  });
  final String userId;
  final bool isActive;
  @override
  List<Object?> get props => [userId, isActive];
}

final class AdminTemporaryPasswordDismissed extends AdminEvent {
  const AdminTemporaryPasswordDismissed();
}

final class AdminStaffInvitationDismissed extends AdminEvent {
  const AdminStaffInvitationDismissed();
}

final class AdminClinicRequested extends AdminEvent {
  const AdminClinicRequested();
}

final class AdminClinicUpdateRequested extends AdminEvent {
  const AdminClinicUpdateRequested({
    required this.name,
    required this.address,
    required this.city,
    required this.openingHours,
  });
  final String name;
  final String address;
  final String city;
  final List<AdminOpeningHours> openingHours;
  @override
  List<Object?> get props => [name, address, city, openingHours];
}

final class AdminDoctorsRequested extends AdminEvent {
  const AdminDoctorsRequested(this.clinicId);
  final String clinicId;
  @override
  List<Object?> get props => [clinicId];
}

final class AdminDoctorScheduleUpdateRequested extends AdminEvent {
  const AdminDoctorScheduleUpdateRequested({
    required this.doctorId,
    required this.schedule,
    required this.slotMinutes,
    required this.clinicId,
  });
  final String doctorId;
  final List<AdminScheduleWindow> schedule;
  final int slotMinutes;
  final String clinicId;
  @override
  List<Object?> get props => [doctorId, schedule, slotMinutes, clinicId];
}

final class AdminAuditRequested extends AdminEvent {
  const AdminAuditRequested({this.action});
  final String? action;
  @override
  List<Object?> get props => [action];
}

class AdminState extends Equatable {
  const AdminState({
    this.overview,
    this.staff = const [],
    this.clinic,
    this.doctors = const [],
    this.auditEntries = const [],
    this.createdAccount,
    this.createdInvitation,
    this.overviewStatus = AdminRequestStatus.idle,
    this.staffStatus = AdminRequestStatus.idle,
    this.actionStatus = AdminRequestStatus.idle,
    this.overviewError,
    this.staffError,
    this.clinicError,
    this.doctorsError,
    this.auditError,
    this.actionError,
    this.actionMessage,
    this.lastAction,
    this.clinicStatus = AdminRequestStatus.idle,
    this.doctorsStatus = AdminRequestStatus.idle,
    this.auditStatus = AdminRequestStatus.idle,
  });

  final AdminOverview? overview;
  final List<AdminStaffMember> staff;
  final AdminClinicProfile? clinic;
  final List<AdminDoctorSchedule> doctors;
  final List<AdminAuditEntry> auditEntries;
  final CreatedStaffAccount? createdAccount;
  final AdminStaffInvitation? createdInvitation;
  final AdminRequestStatus overviewStatus;
  final AdminRequestStatus staffStatus;
  final AdminRequestStatus actionStatus;
  final String? overviewError;
  final String? staffError;
  final String? clinicError;
  final String? doctorsError;
  final String? auditError;
  final String? actionError;
  final String? actionMessage;
  final String? lastAction;
  final AdminRequestStatus clinicStatus;
  final AdminRequestStatus doctorsStatus;
  final AdminRequestStatus auditStatus;

  AdminState copyWith({
    AdminOverview? overview,
    List<AdminStaffMember>? staff,
    AdminClinicProfile? clinic,
    List<AdminDoctorSchedule>? doctors,
    List<AdminAuditEntry>? auditEntries,
    CreatedStaffAccount? createdAccount,
    AdminStaffInvitation? createdInvitation,
    AdminRequestStatus? overviewStatus,
    AdminRequestStatus? staffStatus,
    AdminRequestStatus? actionStatus,
    String? overviewError,
    String? staffError,
    String? clinicError,
    String? doctorsError,
    String? auditError,
    String? actionError,
    String? actionMessage,
    String? lastAction,
    AdminRequestStatus? clinicStatus,
    AdminRequestStatus? doctorsStatus,
    AdminRequestStatus? auditStatus,
    bool clearOverviewError = false,
    bool clearStaffError = false,
    bool clearClinicError = false,
    bool clearDoctorsError = false,
    bool clearAuditError = false,
    bool clearActionError = false,
    bool clearActionMessage = false,
    bool clearCreatedAccount = false,
    bool clearCreatedInvitation = false,
  }) => AdminState(
    overview: overview ?? this.overview,
    staff: staff ?? this.staff,
    clinic: clinic ?? this.clinic,
    doctors: doctors ?? this.doctors,
    auditEntries: auditEntries ?? this.auditEntries,
    createdAccount: clearCreatedAccount
        ? null
        : createdAccount ?? this.createdAccount,
    createdInvitation: clearCreatedInvitation
        ? null
        : createdInvitation ?? this.createdInvitation,
    overviewStatus: overviewStatus ?? this.overviewStatus,
    staffStatus: staffStatus ?? this.staffStatus,
    clinicStatus: clinicStatus ?? this.clinicStatus,
    doctorsStatus: doctorsStatus ?? this.doctorsStatus,
    auditStatus: auditStatus ?? this.auditStatus,
    actionStatus: actionStatus ?? this.actionStatus,
    overviewError: clearOverviewError
        ? null
        : overviewError ?? this.overviewError,
    staffError: clearStaffError ? null : staffError ?? this.staffError,
    clinicError: clearClinicError ? null : clinicError ?? this.clinicError,
    doctorsError: clearDoctorsError ? null : doctorsError ?? this.doctorsError,
    auditError: clearAuditError ? null : auditError ?? this.auditError,
    actionError: clearActionError ? null : actionError ?? this.actionError,
    actionMessage: clearActionMessage
        ? null
        : actionMessage ?? this.actionMessage,
    lastAction: lastAction ?? this.lastAction,
  );

  @override
  List<Object?> get props => [
    overview,
    staff,
    clinic,
    doctors,
    auditEntries,
    createdAccount,
    createdInvitation,
    overviewStatus,
    staffStatus,
    clinicStatus,
    doctorsStatus,
    auditStatus,
    actionStatus,
    overviewError,
    staffError,
    clinicError,
    doctorsError,
    auditError,
    actionError,
    actionMessage,
    lastAction,
  ];
}

class AdminBloc extends Bloc<AdminEvent, AdminState> {
  AdminBloc(this._useCases) : super(const AdminState()) {
    on<AdminOverviewRequested>(_onOverview);
    on<AdminStaffRequested>(_onStaff);
    on<AdminStaffCreationRequested>(_onCreateStaff);
    on<AdminStaffInvitationCreationRequested>(_onCreateStaffInvitation);
    on<AdminStaffStatusRequested>(_onStaffStatus);
    on<AdminClinicRequested>(_onClinic);
    on<AdminClinicUpdateRequested>(_onClinicUpdate);
    on<AdminDoctorsRequested>(_onDoctors);
    on<AdminDoctorScheduleUpdateRequested>(_onDoctorScheduleUpdate);
    on<AdminAuditRequested>(_onAudit);
    on<AdminTemporaryPasswordDismissed>(
      (event, emit) => emit(
        state.copyWith(clearCreatedAccount: true, clearCreatedInvitation: true),
      ),
    );
    on<AdminStaffInvitationDismissed>(
      (event, emit) => emit(state.copyWith(clearCreatedInvitation: true)),
    );
  }

  final AdminUseCases _useCases;
  int _staffVersion = 0;

  Future<void> _onOverview(
    AdminOverviewRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        overviewStatus: AdminRequestStatus.loading,
        clearOverviewError: true,
      ),
    );
    final result = await _useCases.getOverview();
    switch (result) {
      case Success<AdminOverview>(:final value):
        emit(
          state.copyWith(
            overview: value,
            overviewStatus: AdminRequestStatus.success,
          ),
        );
      case Failed<AdminOverview>(:final failure):
        emit(
          state.copyWith(
            overviewStatus: AdminRequestStatus.failure,
            overviewError: failure.message,
          ),
        );
    }
  }

  Future<void> _onStaff(
    AdminStaffRequested event,
    Emitter<AdminState> emit,
  ) async {
    final version = ++_staffVersion;
    emit(
      state.copyWith(
        staffStatus: AdminRequestStatus.loading,
        clearStaffError: true,
      ),
    );
    final result = await _useCases.getStaff();
    if (version != _staffVersion) return;
    switch (result) {
      case Success<List<AdminStaffMember>>(:final value):
        emit(
          state.copyWith(staff: value, staffStatus: AdminRequestStatus.success),
        );
      case Failed<List<AdminStaffMember>>(:final failure):
        emit(
          state.copyWith(
            staffStatus: AdminRequestStatus.failure,
            staffError: failure.message,
          ),
        );
    }
  }

  Future<void> _onCreateStaff(
    AdminStaffCreationRequested event,
    Emitter<AdminState> emit,
  ) async {
    if (state.actionStatus == AdminRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: AdminRequestStatus.loading,
        lastAction: 'create',
        clearActionError: true,
        clearActionMessage: true,
        clearCreatedAccount: true,
        clearCreatedInvitation: true,
      ),
    );
    final result = await _useCases.createStaff(
      name: event.name,
      email: event.email,
      role: event.role,
      phone: event.phone,
      speciality: event.speciality,
    );
    switch (result) {
      case Success<CreatedStaffAccount>(:final value):
        emit(
          state.copyWith(
            createdAccount: value,
            actionStatus: AdminRequestStatus.success,
            actionMessage: 'Le compte a été créé.',
          ),
        );
        add(const AdminStaffRequested());
      case Failed<CreatedStaffAccount>(:final failure):
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onCreateStaffInvitation(
    AdminStaffInvitationCreationRequested event,
    Emitter<AdminState> emit,
  ) async {
    if (state.actionStatus == AdminRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: AdminRequestStatus.loading,
        lastAction: 'inviteStaff',
        clearActionError: true,
        clearActionMessage: true,
        clearCreatedAccount: true,
        clearCreatedInvitation: true,
      ),
    );
    final result = await _useCases.createStaffInvitation(
      email: event.email,
      role: event.role,
      speciality: event.speciality,
    );
    switch (result) {
      case Success<AdminStaffInvitation>(:final value):
        emit(
          state.copyWith(
            createdInvitation: value,
            actionStatus: AdminRequestStatus.success,
            actionMessage: 'Le code d’invitation a été créé.',
          ),
        );
      case Failed<AdminStaffInvitation>(:final failure):
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onStaffStatus(
    AdminStaffStatusRequested event,
    Emitter<AdminState> emit,
  ) async {
    if (state.actionStatus == AdminRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: AdminRequestStatus.loading,
        lastAction: 'staffStatus',
        clearActionError: true,
        clearActionMessage: true,
      ),
    );
    final result = await _useCases.setStaffActive(
      userId: event.userId,
      isActive: event.isActive,
    );
    switch (result) {
      case Success<AdminStaffMember>():
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.success,
            actionMessage: event.isActive
                ? 'Le compte a été réactivé.'
                : 'Le compte a été désactivé.',
          ),
        );
        add(const AdminStaffRequested());
      case Failed<AdminStaffMember>(:final failure):
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onClinic(
    AdminClinicRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        clinicStatus: AdminRequestStatus.loading,
        clearClinicError: true,
      ),
    );
    final result = await _useCases.getClinic();
    switch (result) {
      case Success<AdminClinicProfile>(:final value):
        emit(
          state.copyWith(
            clinic: value,
            clinicStatus: AdminRequestStatus.success,
          ),
        );
      case Failed<AdminClinicProfile>(:final failure):
        emit(
          state.copyWith(
            clinicStatus: AdminRequestStatus.failure,
            clinicError: failure.message,
          ),
        );
    }
  }

  Future<void> _onClinicUpdate(
    AdminClinicUpdateRequested event,
    Emitter<AdminState> emit,
  ) async {
    if (state.actionStatus == AdminRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: AdminRequestStatus.loading,
        lastAction: 'updateClinic',
        clearActionError: true,
        clearActionMessage: true,
      ),
    );
    final result = await _useCases.updateClinic(
      name: event.name,
      address: event.address,
      city: event.city,
      openingHours: event.openingHours,
    );
    switch (result) {
      case Success<AdminClinicProfile>(:final value):
        emit(
          state.copyWith(
            clinic: value,
            actionStatus: AdminRequestStatus.success,
            actionMessage:
                'Les informations de la clinique ont été enregistrées.',
          ),
        );
      case Failed<AdminClinicProfile>(:final failure):
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onDoctors(
    AdminDoctorsRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        doctorsStatus: AdminRequestStatus.loading,
        clearDoctorsError: true,
      ),
    );
    final result = await _useCases.getDoctors(clinicId: event.clinicId);
    switch (result) {
      case Success<List<AdminDoctorSchedule>>(:final value):
        emit(
          state.copyWith(
            doctors: value,
            doctorsStatus: AdminRequestStatus.success,
          ),
        );
      case Failed<List<AdminDoctorSchedule>>(:final failure):
        emit(
          state.copyWith(
            doctorsStatus: AdminRequestStatus.failure,
            doctorsError: failure.message,
          ),
        );
    }
  }

  Future<void> _onDoctorScheduleUpdate(
    AdminDoctorScheduleUpdateRequested event,
    Emitter<AdminState> emit,
  ) async {
    if (state.actionStatus == AdminRequestStatus.loading) return;
    emit(
      state.copyWith(
        actionStatus: AdminRequestStatus.loading,
        lastAction: 'updateSchedule',
        clearActionError: true,
        clearActionMessage: true,
      ),
    );
    final result = await _useCases.updateDoctorSchedule(
      doctorId: event.doctorId,
      schedule: event.schedule,
      slotMinutes: event.slotMinutes,
    );
    switch (result) {
      case Success<AdminDoctorSchedule>():
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.success,
            actionMessage: 'Le planning du médecin a été enregistré.',
          ),
        );
        add(AdminDoctorsRequested(event.clinicId));
      case Failed<AdminDoctorSchedule>(:final failure):
        emit(
          state.copyWith(
            actionStatus: AdminRequestStatus.failure,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<void> _onAudit(
    AdminAuditRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        auditStatus: AdminRequestStatus.loading,
        clearAuditError: true,
      ),
    );
    final result = await _useCases.getAuditLogs(action: event.action);
    switch (result) {
      case Success<List<AdminAuditEntry>>(:final value):
        emit(
          state.copyWith(
            auditEntries: value,
            auditStatus: AdminRequestStatus.success,
          ),
        );
      case Failed<List<AdminAuditEntry>>(:final failure):
        emit(
          state.copyWith(
            auditStatus: AdminRequestStatus.failure,
            auditError: failure.message,
          ),
        );
    }
  }
}
