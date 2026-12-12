import '../../../../core/result/result.dart';
import '../entities/admin_entities.dart';

abstract interface class AdminRepository {
  Future<Result<AdminOverview>> getOverview();

  Future<Result<List<AdminStaffMember>>> getStaff();

  Future<Result<CreatedStaffAccount>> createStaff({
    required String name,
    required String email,
    required String role,
    String? phone,
    String? speciality,
  });

  Future<Result<AdminStaffInvitation>> createStaffInvitation({
    required String email,
    required String role,
    String? speciality,
  });

  Future<Result<AdminStaffMember>> setStaffActive({
    required String userId,
    required bool isActive,
  });

  Future<Result<AdminClinicProfile>> getClinic();

  Future<Result<AdminClinicProfile>> updateClinic({
    required String name,
    required String address,
    required String city,
    required List<AdminOpeningHours> openingHours,
  });

  Future<Result<List<AdminDoctorSchedule>>> getDoctors({
    required String clinicId,
  });

  Future<Result<AdminDoctorSchedule>> updateDoctorSchedule({
    required String doctorId,
    required List<AdminScheduleWindow> schedule,
    required int slotMinutes,
  });

  Future<Result<List<AdminAuditEntry>>> getAuditLogs({String? action});
}
