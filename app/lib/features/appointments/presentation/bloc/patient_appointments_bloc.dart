import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../../domain/entities/appointment_entities.dart';
import '../../domain/usecases/patient_appointment_use_cases.dart';

enum RequestStatus { idle, loading, success, failure }

sealed class PatientAppointmentsEvent extends Equatable {
  const PatientAppointmentsEvent();

  @override
  List<Object?> get props => [];
}

final class ClinicAppointmentContextRequested extends PatientAppointmentsEvent {
  const ClinicAppointmentContextRequested(this.clinicId);
  final String clinicId;

  @override
  List<Object?> get props => [clinicId];
}

final class AppointmentSlotsRequested extends PatientAppointmentsEvent {
  const AppointmentSlotsRequested({
    required this.clinicId,
    required this.doctorId,
    required this.date,
  });

  final String clinicId;
  final String doctorId;
  final String date;

  @override
  List<Object?> get props => [clinicId, doctorId, date];
}

final class AppointmentBookingRequested extends PatientAppointmentsEvent {
  const AppointmentBookingRequested({
    required this.doctorId,
    required this.date,
    required this.startTime,
  });

  final String doctorId;
  final String date;
  final String startTime;

  @override
  List<Object?> get props => [doctorId, date, startTime];
}

final class MyAppointmentsRequested extends PatientAppointmentsEvent {
  const MyAppointmentsRequested();
}

final class AppointmentQrRequested extends PatientAppointmentsEvent {
  const AppointmentQrRequested(this.appointmentId);
  final String appointmentId;

  @override
  List<Object?> get props => [appointmentId];
}

final class AppointmentCancellationRequested extends PatientAppointmentsEvent {
  const AppointmentCancellationRequested(this.appointmentId);
  final String appointmentId;

  @override
  List<Object?> get props => [appointmentId];
}

class PatientAppointmentsState extends Equatable {
  const PatientAppointmentsState({
    this.clinic,
    this.doctors = const [],
    this.slots = const [],
    this.appointments = const [],
    this.qr,
    this.createdAppointment,
    this.selectedDate = '',
    this.clinicStatus = RequestStatus.idle,
    this.doctorsStatus = RequestStatus.idle,
    this.slotsStatus = RequestStatus.idle,
    this.bookingStatus = RequestStatus.idle,
    this.appointmentsStatus = RequestStatus.idle,
    this.qrStatus = RequestStatus.idle,
    this.cancellationStatus = RequestStatus.idle,
    this.clinicError,
    this.doctorsError,
    this.slotsError,
    this.bookingError,
    this.appointmentsError,
    this.qrError,
    this.cancellationError,
  });

  final Clinic? clinic;
  final List<ClinicDoctor> doctors;
  final List<AppointmentSlot> slots;
  final List<ClinicAppointment> appointments;
  final AppointmentQr? qr;
  final ClinicAppointment? createdAppointment;
  final String selectedDate;
  final RequestStatus clinicStatus;
  final RequestStatus doctorsStatus;
  final RequestStatus slotsStatus;
  final RequestStatus bookingStatus;
  final RequestStatus appointmentsStatus;
  final RequestStatus qrStatus;
  final RequestStatus cancellationStatus;
  final String? clinicError;
  final String? doctorsError;
  final String? slotsError;
  final String? bookingError;
  final String? appointmentsError;
  final String? qrError;
  final String? cancellationError;

  PatientAppointmentsState copyWith({
    Clinic? clinic,
    List<ClinicDoctor>? doctors,
    List<AppointmentSlot>? slots,
    List<ClinicAppointment>? appointments,
    AppointmentQr? qr,
    ClinicAppointment? createdAppointment,
    String? selectedDate,
    RequestStatus? clinicStatus,
    RequestStatus? doctorsStatus,
    RequestStatus? slotsStatus,
    RequestStatus? bookingStatus,
    RequestStatus? appointmentsStatus,
    RequestStatus? qrStatus,
    RequestStatus? cancellationStatus,
    String? clinicError,
    String? doctorsError,
    String? slotsError,
    String? bookingError,
    String? appointmentsError,
    String? qrError,
    String? cancellationError,
    bool clearClinicError = false,
    bool clearDoctorsError = false,
    bool clearSlotsError = false,
    bool clearBookingError = false,
    bool clearAppointmentsError = false,
    bool clearQrError = false,
    bool clearCancellationError = false,
    bool clearQr = false,
    bool clearCreatedAppointment = false,
  }) => PatientAppointmentsState(
    clinic: clinic ?? this.clinic,
    doctors: doctors ?? this.doctors,
    slots: slots ?? this.slots,
    appointments: appointments ?? this.appointments,
    qr: clearQr ? null : qr ?? this.qr,
    createdAppointment: clearCreatedAppointment
        ? null
        : createdAppointment ?? this.createdAppointment,
    selectedDate: selectedDate ?? this.selectedDate,
    clinicStatus: clinicStatus ?? this.clinicStatus,
    doctorsStatus: doctorsStatus ?? this.doctorsStatus,
    slotsStatus: slotsStatus ?? this.slotsStatus,
    bookingStatus: bookingStatus ?? this.bookingStatus,
    appointmentsStatus: appointmentsStatus ?? this.appointmentsStatus,
    qrStatus: qrStatus ?? this.qrStatus,
    cancellationStatus: cancellationStatus ?? this.cancellationStatus,
    clinicError: clearClinicError ? null : clinicError ?? this.clinicError,
    doctorsError: clearDoctorsError ? null : doctorsError ?? this.doctorsError,
    slotsError: clearSlotsError ? null : slotsError ?? this.slotsError,
    bookingError: clearBookingError ? null : bookingError ?? this.bookingError,
    appointmentsError: clearAppointmentsError
        ? null
        : appointmentsError ?? this.appointmentsError,
    qrError: clearQrError ? null : qrError ?? this.qrError,
    cancellationError: clearCancellationError
        ? null
        : cancellationError ?? this.cancellationError,
  );

  @override
  List<Object?> get props => [
    clinic,
    doctors,
    slots,
    appointments,
    qr,
    createdAppointment,
    selectedDate,
    clinicStatus,
    doctorsStatus,
    slotsStatus,
    bookingStatus,
    appointmentsStatus,
    qrStatus,
    cancellationStatus,
    clinicError,
    doctorsError,
    slotsError,
    bookingError,
    appointmentsError,
    qrError,
    cancellationError,
  ];
}

class PatientAppointmentsBloc
    extends Bloc<PatientAppointmentsEvent, PatientAppointmentsState> {
  PatientAppointmentsBloc(this._useCases)
    : super(
        PatientAppointmentsState(selectedDate: _formatDate(DateTime.now())),
      ) {
    on<ClinicAppointmentContextRequested>(_onClinicRequested);
    on<AppointmentSlotsRequested>(_onSlotsRequested);
    on<AppointmentBookingRequested>(_onBookingRequested);
    on<MyAppointmentsRequested>(_onAppointmentsRequested);
    on<AppointmentQrRequested>(_onQrRequested);
    on<AppointmentCancellationRequested>(_onCancellationRequested);
  }

  final PatientAppointmentUseCases _useCases;
  int _clinicRequestVersion = 0;
  int _slotsRequestVersion = 0;

  Future<void> _onClinicRequested(
    ClinicAppointmentContextRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    final requestVersion = ++_clinicRequestVersion;
    emit(
      state.copyWith(
        clinicStatus: RequestStatus.loading,
        doctorsStatus: RequestStatus.loading,
        clearClinicError: true,
        clearDoctorsError: true,
      ),
    );
    final clinicResult = await _useCases.getClinic(event.clinicId);
    if (requestVersion != _clinicRequestVersion) return;
    switch (clinicResult) {
      case Success<Clinic>(:final value):
        emit(
          state.copyWith(clinic: value, clinicStatus: RequestStatus.success),
        );
      case Failed<Clinic>(:final failure):
        emit(
          state.copyWith(
            clinicStatus: RequestStatus.failure,
            clinicError: failure.message,
            doctorsStatus: RequestStatus.failure,
            doctorsError: failure.message,
          ),
        );
        return;
    }
    final doctorsResult = await _useCases.getDoctors(event.clinicId);
    if (requestVersion != _clinicRequestVersion) return;
    switch (doctorsResult) {
      case Success<List<ClinicDoctor>>(:final value):
        emit(
          state.copyWith(doctors: value, doctorsStatus: RequestStatus.success),
        );
      case Failed<List<ClinicDoctor>>(:final failure):
        emit(
          state.copyWith(
            doctorsStatus: RequestStatus.failure,
            doctorsError: failure.message,
          ),
        );
    }
  }

  Future<void> _onSlotsRequested(
    AppointmentSlotsRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    final requestVersion = ++_slotsRequestVersion;
    emit(
      state.copyWith(
        selectedDate: event.date,
        slotsStatus: RequestStatus.loading,
        clearSlotsError: true,
      ),
    );
    final result = await _useCases.getSlots(
      clinicId: event.clinicId,
      doctorId: event.doctorId,
      date: event.date,
    );
    if (requestVersion != _slotsRequestVersion) return;
    switch (result) {
      case Success<AppointmentSlots>(:final value):
        emit(
          state.copyWith(
            slots: value.slots,
            selectedDate: value.date,
            slotsStatus: RequestStatus.success,
          ),
        );
      case Failed<AppointmentSlots>(:final failure):
        emit(
          state.copyWith(
            slotsStatus: RequestStatus.failure,
            slotsError: failure.message,
          ),
        );
    }
  }

  Future<void> _onBookingRequested(
    AppointmentBookingRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    if (state.bookingStatus == RequestStatus.loading) return;
    emit(
      state.copyWith(
        bookingStatus: RequestStatus.loading,
        clearBookingError: true,
        clearCreatedAppointment: true,
      ),
    );
    final result = await _useCases.bookAppointment(
      doctorId: event.doctorId,
      date: event.date,
      startTime: event.startTime,
    );
    switch (result) {
      case Success<ClinicAppointment>(:final value):
        emit(
          state.copyWith(
            createdAppointment: value,
            bookingStatus: RequestStatus.success,
          ),
        );
      case Failed<ClinicAppointment>(:final failure):
        emit(
          state.copyWith(
            bookingStatus: RequestStatus.failure,
            bookingError: failure.message,
          ),
        );
    }
  }

  Future<void> _onAppointmentsRequested(
    MyAppointmentsRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    emit(
      state.copyWith(
        appointmentsStatus: RequestStatus.loading,
        clearAppointmentsError: true,
      ),
    );
    final result = await _useCases.getMyAppointments();
    switch (result) {
      case Success<List<ClinicAppointment>>(:final value):
        emit(
          state.copyWith(
            appointments: value,
            appointmentsStatus: RequestStatus.success,
          ),
        );
      case Failed<List<ClinicAppointment>>(:final failure):
        emit(
          state.copyWith(
            appointmentsStatus: RequestStatus.failure,
            appointmentsError: failure.message,
          ),
        );
    }
  }

  Future<void> _onQrRequested(
    AppointmentQrRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    emit(
      state.copyWith(
        qrStatus: RequestStatus.loading,
        clearQr: true,
        clearQrError: true,
      ),
    );
    final result = await _useCases.getAppointmentQr(event.appointmentId);
    switch (result) {
      case Success<AppointmentQr>(:final value):
        emit(state.copyWith(qr: value, qrStatus: RequestStatus.success));
      case Failed<AppointmentQr>(:final failure):
        emit(
          state.copyWith(
            qrStatus: RequestStatus.failure,
            qrError: failure.message,
          ),
        );
    }
  }

  Future<void> _onCancellationRequested(
    AppointmentCancellationRequested event,
    Emitter<PatientAppointmentsState> emit,
  ) async {
    emit(
      state.copyWith(
        cancellationStatus: RequestStatus.loading,
        clearCancellationError: true,
      ),
    );
    final result = await _useCases.cancelAppointment(event.appointmentId);
    switch (result) {
      case Success<void>():
        emit(state.copyWith(cancellationStatus: RequestStatus.success));
        add(const MyAppointmentsRequested());
      case Failed<void>(:final failure):
        emit(
          state.copyWith(
            cancellationStatus: RequestStatus.failure,
            cancellationError: failure.message,
          ),
        );
    }
  }
}

String _formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
