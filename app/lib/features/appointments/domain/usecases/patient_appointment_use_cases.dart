import '../../../../core/result/result.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../entities/appointment_entities.dart';
import '../repositories/patient_appointments_repository.dart';

/// Patient-facing appointment actions kept behind the domain repository.
class PatientAppointmentUseCases {
  const PatientAppointmentUseCases(this._repository);

  final PatientAppointmentsRepository _repository;

  Future<Result<Clinic>> getClinic(String clinicId) =>
      _repository.getClinic(clinicId);

  Future<Result<List<ClinicDoctor>>> getDoctors(String clinicId) =>
      _repository.getDoctors(clinicId);

  Future<Result<AppointmentSlots>> getSlots({
    required String clinicId,
    required String doctorId,
    required String date,
  }) =>
      _repository.getSlots(clinicId: clinicId, doctorId: doctorId, date: date);

  Future<Result<ClinicAppointment>> bookAppointment({
    required String doctorId,
    required String date,
    required String startTime,
  }) => _repository.bookAppointment(
    doctorId: doctorId,
    date: date,
    startTime: startTime,
  );

  Future<Result<List<ClinicAppointment>>> getMyAppointments() =>
      _repository.getMyAppointments();

  Future<Result<AppointmentQr>> getAppointmentQr(String appointmentId) =>
      _repository.getAppointmentQr(appointmentId);

  Future<Result<void>> cancelAppointment(String appointmentId) =>
      _repository.cancelAppointment(appointmentId);
}
