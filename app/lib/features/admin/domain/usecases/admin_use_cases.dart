import '../../../../core/result/result.dart';
import '../entities/admin_entities.dart';
import '../repositories/admin_repository.dart';

class AdminUseCases {
  const AdminUseCases(this._repository);
  final AdminRepository _repository;

  Future<Result<AdminOverview>> getOverview() => _repository.getOverview();

  Future<Result<List<AdminStaffMember>>> getStaff() => _repository.getStaff();

  Future<Result<CreatedStaffAccount>> createStaff({
    required String name,
    required String email,
    required String role,
    String? phone,
    String? speciality,
  }) => _repository.createStaff(
    name: name,
    email: email,
    role: role,
    phone: phone,
    speciality: speciality,
  );

  Future<Result<AdminStaffInvitation>> createStaffInvitation({
    required String email,
    required String role,
    String? speciality,
  }) => _repository.createStaffInvitation(
    email: email,
    role: role,
    speciality: speciality,
  );

  Future<Result<AdminStaffMember>> setStaffActive({
    required String userId,
    required bool isActive,
  }) => _repository.setStaffActive(userId: userId, isActive: isActive);

  Future<Result<AdminClinicProfile>> getClinic() => _repository.getClinic();

  Future<Result<AdminClinicProfile>> updateClinic({
    required String name,
    required String address,
    required String city,
    required List<AdminOpeningHours> openingHours,
  }) => _repository.updateClinic(
    name: name,
    address: address,
    city: city,
    openingHours: openingHours,
  );

  Future<Result<List<AdminDoctorSchedule>>> getDoctors({
    required String clinicId,
  }) => _repository.getDoctors(clinicId: clinicId);

  Future<Result<AdminDoctorSchedule>> updateDoctorSchedule({
    required String doctorId,
    required List<AdminScheduleWindow> schedule,
    required int slotMinutes,
  }) => _repository.updateDoctorSchedule(
    doctorId: doctorId,
    schedule: schedule,
    slotMinutes: slotMinutes,
  );

  Future<Result<List<AdminAuditEntry>>> getAuditLogs({String? action}) =>
      _repository.getAuditLogs(action: action);
}
