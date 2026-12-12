import 'package:equatable/equatable.dart';

import '../../../clinics/domain/entities/clinic.dart';

class ClinicDoctor extends Equatable {
  const ClinicDoctor({
    required this.id,
    required this.clinicId,
    required this.fullName,
    required this.speciality,
    required this.slotMinutes,
  });

  final String id;
  final String clinicId;
  final String fullName;
  final String speciality;
  final int slotMinutes;

  @override
  List<Object?> get props => [id, clinicId, fullName, speciality, slotMinutes];
}

class AppointmentSlot extends Equatable {
  const AppointmentSlot({
    required this.startTime,
    required this.endTime,
    required this.available,
  });

  final String startTime;
  final String endTime;
  final bool available;

  @override
  List<Object?> get props => [startTime, endTime, available];
}

class ClinicAppointment extends Equatable {
  const ClinicAppointment({
    required this.id,
    required this.doctorId,
    required this.clinicId,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.doctorName,
  });

  final String id;
  final String doctorId;
  final String clinicId;
  final String date;
  final String startTime;
  final String endTime;
  final String status;
  final String? doctorName;

  @override
  List<Object?> get props => [
    id,
    doctorId,
    clinicId,
    date,
    startTime,
    endTime,
    status,
    doctorName,
  ];
}

class AppointmentQr extends Equatable {
  const AppointmentQr({
    required this.appointment,
    required this.token,
    required this.expiresInMinutes,
  });

  final ClinicAppointment appointment;
  final String token;
  final int expiresInMinutes;

  @override
  List<Object?> get props => [appointment, token, expiresInMinutes];
}

class ClinicAppointmentContext extends Equatable {
  const ClinicAppointmentContext({required this.clinic, required this.doctors});

  final Clinic clinic;
  final List<ClinicDoctor> doctors;

  @override
  List<Object?> get props => [clinic, doctors];
}

class AppointmentSlots extends Equatable {
  const AppointmentSlots({
    required this.doctorId,
    required this.date,
    required this.slots,
  });

  final String doctorId;
  final String date;
  final List<AppointmentSlot> slots;

  @override
  List<Object?> get props => [doctorId, date, slots];
}
