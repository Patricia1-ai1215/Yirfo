import '../../../clinics/data/models/clinic_model.dart';
import '../../domain/entities/appointment_entities.dart';

class ClinicDoctorModel extends ClinicDoctor {
  const ClinicDoctorModel({
    required super.id,
    required super.clinicId,
    required super.fullName,
    required super.speciality,
    required super.slotMinutes,
  });

  factory ClinicDoctorModel.fromJson(Map<String, dynamic> json) =>
      ClinicDoctorModel(
        id: json['id']?.toString() ?? '',
        clinicId: json['clinicId']?.toString() ?? '',
        fullName: json['fullName']?.toString() ?? 'Médecin',
        speciality: json['speciality']?.toString() ?? 'Médecine générale',
        slotMinutes: _asInt(json['slotMinutes'], 30),
      );
}

class AppointmentSlotModel extends AppointmentSlot {
  const AppointmentSlotModel({
    required super.startTime,
    required super.endTime,
    required super.available,
  });

  factory AppointmentSlotModel.fromJson(Map<String, dynamic> json) =>
      AppointmentSlotModel(
        startTime: json['startTime']?.toString() ?? '',
        endTime: json['endTime']?.toString() ?? '',
        available: json['available'] == true,
      );
}

class ClinicAppointmentModel extends ClinicAppointment {
  const ClinicAppointmentModel({
    required super.id,
    required super.doctorId,
    required super.clinicId,
    required super.date,
    required super.startTime,
    required super.endTime,
    required super.status,
    super.doctorName,
  });

  factory ClinicAppointmentModel.fromJson(Map<String, dynamic> json) =>
      ClinicAppointmentModel(
        id: json['id']?.toString() ?? '',
        doctorId: json['doctorId']?.toString() ?? '',
        clinicId: json['clinicId']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
        startTime: json['startTime']?.toString() ?? '',
        endTime: json['endTime']?.toString() ?? '',
        status: json['status']?.toString() ?? 'BOOKED',
        doctorName: json['doctorName']?.toString(),
      );
}

class AppointmentQrModel extends AppointmentQr {
  const AppointmentQrModel({
    required super.appointment,
    required super.token,
    required super.expiresInMinutes,
  });

  factory AppointmentQrModel.fromJson(Map<String, dynamic> json) =>
      AppointmentQrModel(
        appointment: ClinicAppointmentModel.fromJson(
          _asMap(json['appointment']),
        ),
        token: json['token']?.toString() ?? '',
        expiresInMinutes: _asInt(json['expiresInMinutes'], 5),
      );
}

ClinicModel clinicModelFromJson(Map<String, dynamic> json) =>
    ClinicModel.fromJson(json);

Map<String, dynamic> _asMap(Object? value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

int _asInt(Object? value, int fallback) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? fallback;
