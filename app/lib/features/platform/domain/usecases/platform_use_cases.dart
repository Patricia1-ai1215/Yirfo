import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../entities/platform_entities.dart';
import '../repositories/platform_repository.dart';

class PlatformUseCases {
  const PlatformUseCases(this._repository);
  final PlatformRepository _repository;

  Future<Result<PlatformStats>> getStats() => _repository.getStats();

  Future<Result<List<PlatformClinic>>> getClinics({
    String? query,
    String? status,
  }) => _repository.getClinics(query: query, status: status);

  Future<Result<PlatformClinic>> getClinic(String clinicId) =>
      _repository.getClinic(clinicId);

  Future<Result<PlatformClinicCreation>> createClinic({
    required String name,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String adminEmail,
  }) => _repository.createClinic(
    name: name,
    city: city,
    address: address,
    phone: phone,
    adminName: adminName,
    adminEmail: adminEmail,
  );

  Future<Result<void>> uploadClinicLogo({
    required String clinicId,
    required Uint8List bytes,
    required String contentType,
  }) => _repository.uploadClinicLogo(
    clinicId: clinicId,
    bytes: bytes,
    contentType: contentType,
  );

  Future<Result<PlatformClinic>> setClinicStatus({
    required String clinicId,
    required String status,
    String? reason,
  }) => _repository.setClinicStatus(
    clinicId: clinicId,
    status: status,
    reason: reason,
  );

  Future<Result<List<PlatformAuditEntry>>> getAuditLogs({String? action}) =>
      _repository.getAuditLogs(action: action);
}
