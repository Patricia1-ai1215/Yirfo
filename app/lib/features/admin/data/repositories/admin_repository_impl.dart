import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/admin_entities.dart';
import '../../domain/repositories/admin_repository.dart';
import '../datasources/admin_remote_data_source.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl(this._remoteDataSource);
  final AdminRemoteDataSource _remoteDataSource;

  @override
  Future<Result<AdminOverview>> getOverview() =>
      _request(() => _remoteDataSource.fetchOverview());

  @override
  Future<Result<List<AdminStaffMember>>> getStaff() =>
      _request(() => _remoteDataSource.fetchStaff());

  @override
  Future<Result<CreatedStaffAccount>> createStaff({
    required String name,
    required String email,
    required String role,
    String? phone,
    String? speciality,
  }) => _request(
    () => _remoteDataSource.createStaff(
      name: name,
      email: email,
      role: role,
      phone: phone,
      speciality: speciality,
    ),
  );

  @override
  Future<Result<AdminStaffInvitation>> createStaffInvitation({
    required String email,
    required String role,
    String? speciality,
  }) => _request(
    () => _remoteDataSource.createStaffInvitation(
      email: email,
      role: role,
      speciality: speciality,
    ),
  );

  @override
  Future<Result<AdminStaffMember>> setStaffActive({
    required String userId,
    required bool isActive,
  }) => _request(
    () => _remoteDataSource.setStaffActive(userId: userId, isActive: isActive),
  );

  @override
  Future<Result<AdminClinicProfile>> getClinic() =>
      _request(() => _remoteDataSource.fetchClinic());

  @override
  Future<Result<AdminClinicProfile>> updateClinic({
    required String name,
    required String address,
    required String city,
    required List<AdminOpeningHours> openingHours,
  }) => _request(
    () => _remoteDataSource.updateClinic(
      name: name,
      address: address,
      city: city,
      openingHours: openingHours,
    ),
  );

  @override
  Future<Result<List<AdminDoctorSchedule>>> getDoctors({
    required String clinicId,
  }) => _request(() => _remoteDataSource.fetchDoctors(clinicId: clinicId));

  @override
  Future<Result<AdminDoctorSchedule>> updateDoctorSchedule({
    required String doctorId,
    required List<AdminScheduleWindow> schedule,
    required int slotMinutes,
  }) => _request(
    () => _remoteDataSource.updateDoctorSchedule(
      doctorId: doctorId,
      schedule: schedule,
      slotMinutes: slotMinutes,
    ),
  );

  @override
  Future<Result<List<AdminAuditEntry>>> getAuditLogs({String? action}) =>
      _request(() => _remoteDataSource.fetchAuditLogs(action: action));

  Future<Result<T>> _request<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    }
  }
}
