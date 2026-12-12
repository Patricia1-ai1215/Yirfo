import 'package:dio/dio.dart';

import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/reception_entities.dart';
import '../../domain/repositories/reception_repository.dart';
import '../datasources/reception_remote_data_source.dart';

class ReceptionRepositoryImpl implements ReceptionRepository {
  ReceptionRepositoryImpl(this._remoteDataSource);
  final ReceptionRemoteDataSource _remoteDataSource;

  @override
  Future<Result<ReceptionQueue>> getQueue(String clinicId) =>
      _request(() => _remoteDataSource.fetchQueue(clinicId));

  @override
  Future<Result<void>> callNext({required String clinicId, String? doctorId}) =>
      _request(() => _remoteDataSource.callNext(clinicId, doctorId));

  @override
  Future<Result<void>> createWalkIn({
    required String clinicId,
    required String fullName,
    String? phone,
  }) => _request(
    () => _remoteDataSource.createWalkIn(
      clinicId: clinicId,
      fullName: fullName,
      phone: phone,
    ),
  );

  @override
  Future<Result<void>> setQueuePause({
    required String clinicId,
    required bool paused,
    String? reason,
  }) => _request(
    () => _remoteDataSource.setQueuePause(
      clinicId: clinicId,
      paused: paused,
      reason: reason,
    ),
  );

  @override
  Future<Result<List<ReceptionAppointment>>> getArrivals(String clinicId) =>
      _request(() => _remoteDataSource.fetchArrivals(clinicId));

  @override
  Future<Result<void>> checkInAppointment({
    required String clinicId,
    required String appointmentId,
  }) => _request(
    () => _remoteDataSource.checkInAppointment(
      clinicId: clinicId,
      appointmentId: appointmentId,
    ),
  );

  @override
  Future<Result<void>> checkInQr({
    required String clinicId,
    required String token,
  }) => _request(
    () => _remoteDataSource.checkInQr(clinicId: clinicId, token: token),
  );

  Future<Result<T>> _request<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }
}
