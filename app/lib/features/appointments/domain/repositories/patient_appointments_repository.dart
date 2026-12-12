import '../../../../core/result/result.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../entities/appointment_entities.dart';

abstract interface class PatientAppointmentsRepository {
  Future<Result<Clinic>> getClinic(String clinicId);

  Future<Result<List<ClinicDoctor>>> getDoctors(String clinicId);

  Future<Result<AppointmentSlots>> getSlots({
    required String clinicId,
    required String doctorId,
    required String date,
  });

  Future<Result<ClinicAppointment>> bookAppointment({
    required String doctorId,
    required String date,
    required String startTime,
  });

  Future<Result<List<ClinicAppointment>>> getMyAppointments();

  Future<Result<AppointmentQr>> getAppointmentQr(String appointmentId);

  Future<Result<void>> cancelAppointment(String appointmentId);
}
