import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../entities/platform_entities.dart';

abstract interface class PlatformRepository {
  Future<Result<PlatformStats>> getStats();
  Future<Result<List<PlatformClinic>>> getClinics({
    String? query,
    String? status,
  });
  Future<Result<PlatformClinic>> getClinic(String clinicId);
  Future<Result<PlatformClinicCreation>> createClinic({
    required String name,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String adminEmail,
  });
  Future<Result<void>> uploadClinicLogo({
    required String clinicId,
    required Uint8List bytes,
    required String contentType,
  });
  Future<Result<PlatformClinic>> setClinicStatus({
    required String clinicId,
    required String status,
    String? reason,
  });
  Future<Result<List<PlatformAuditEntry>>> getAuditLogs({String? action});
}
