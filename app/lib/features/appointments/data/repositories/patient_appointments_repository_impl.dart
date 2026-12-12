import 'package:dio/dio.dart';

import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../../domain/entities/appointment_entities.dart';
import '../../domain/repositories/patient_appointments_repository.dart';
import '../datasources/patient_appointments_remote_data_source.dart';

class PatientAppointmentsRepositoryImpl
    implements PatientAppointmentsRepository {
  PatientAppointmentsRepositoryImpl(this._remoteDataSource);

  final PatientAppointmentsRemoteDataSource _remoteDataSource;

  @override
  Future<Result<Clinic>> getClinic(String clinicId) =>
      _request(() => _remoteDataSource.fetchClinic(clinicId));

  @override
  Future<Result<List<ClinicDoctor>>> getDoctors(String clinicId) =>
      _request(() => _remoteDataSource.fetchDoctors(clinicId));

  @override
  Future<Result<AppointmentSlots>> getSlots({
    required String clinicId,
    required String doctorId,
    required String date,
  }) => _request(() async {
    final slots = await _remoteDataSource.fetchSlots(
      clinicId: clinicId,
      doctorId: doctorId,
      date: date,
    );
    return AppointmentSlots(
      doctorId: slots.doctorId,
      date: slots.date,
      slots: slots.slots,
    );
  });

  @override
  Future<Result<ClinicAppointment>> bookAppointment({
    required String doctorId,
    required String date,
    required String startTime,
  }) => _request(
    () => _remoteDataSource.createAppointment(
      doctorId: doctorId,
      date: date,
      startTime: startTime,
    ),
  );

  @override
  Future<Result<List<ClinicAppointment>>> getMyAppointments() =>
      _request(() => _remoteDataSource.fetchMyAppointments());

  @override
  Future<Result<AppointmentQr>> getAppointmentQr(String appointmentId) =>
      _request(() => _remoteDataSource.fetchAppointmentQr(appointmentId));

  @override
  Future<Result<void>> cancelAppointment(String appointmentId) =>
      _request(() => _remoteDataSource.deleteAppointment(appointmentId));

  Future<Result<T>> _request<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }
}
