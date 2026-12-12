import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/platform_entities.dart';
import '../../domain/repositories/platform_repository.dart';
import '../datasources/platform_remote_data_source.dart';

class PlatformRepositoryImpl implements PlatformRepository {
  PlatformRepositoryImpl(this._remote);
  final PlatformRemoteDataSource _remote;

  @override
  Future<Result<PlatformStats>> getStats() => _guard(_remote.fetchStats);

  @override
  Future<Result<List<PlatformClinic>>> getClinics({
    String? query,
    String? status,
  }) => _guard(() => _remote.fetchClinics(query: query, status: status));

  @override
  Future<Result<PlatformClinic>> getClinic(String clinicId) =>
      _guard(() => _remote.fetchClinic(clinicId));

  @override
  Future<Result<PlatformClinicCreation>> createClinic({
    required String name,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String adminEmail,
  }) => _guard(
    () => _remote.createClinic(
      name: name,
      city: city,
      address: address,
      phone: phone,
      adminName: adminName,
      adminEmail: adminEmail,
    ),
  );

  @override
  Future<Result<void>> uploadClinicLogo({
    required String clinicId,
    required Uint8List bytes,
    required String contentType,
  }) => _guard(
    () => _remote.uploadClinicLogo(
      clinicId: clinicId,
      bytes: bytes,
      contentType: contentType,
    ),
  );

  @override
  Future<Result<PlatformClinic>> setClinicStatus({
    required String clinicId,
    required String status,
    String? reason,
  }) => _guard(
    () => _remote.updateClinicStatus(
      clinicId: clinicId,
      status: status,
      reason: reason,
    ),
  );

  @override
  Future<Result<List<PlatformAuditEntry>>> getAuditLogs({String? action}) =>
      _guard(() => _remote.fetchAuditLogs(action: action));

  Future<Result<T>> _guard<T>(Future<T> Function() request) async {
    try {
      return Success(await request());
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    } on ArgumentError catch (error) {
      return Failed(
        Failure(message: error.message?.toString() ?? 'Invalid request'),
      );
    }
  }
}
