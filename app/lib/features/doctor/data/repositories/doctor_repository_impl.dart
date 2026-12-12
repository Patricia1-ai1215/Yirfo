import 'package:dio/dio.dart';

import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/doctor_entities.dart';
import '../../domain/repositories/doctor_repository.dart';
import '../datasources/doctor_remote_data_source.dart';

class DoctorRepositoryImpl implements DoctorRepository {
  DoctorRepositoryImpl(this._remoteDataSource);

  final DoctorRemoteDataSource _remoteDataSource;

  @override
  Future<Result<DoctorDay>> getToday() =>
      _request(() => _remoteDataSource.fetchToday());

  @override
  Future<Result<DoctorBulkResult>> updateStatuses(
    List<DoctorStatusChange> changes,
  ) => _request(() => _remoteDataSource.updateStatuses(changes));

  @override
  Future<Result<void>> undoBatch(String batchId) =>
      _request(() => _remoteDataSource.undoBatch(batchId));

  @override
  Future<Result<DoctorHistory>> getHistory({
    required String from,
    required String to,
    required String range,
  }) => _request(
    () => _remoteDataSource.fetchHistory(from: from, to: to, range: range),
  );

  Future<Result<T>> _request<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }
}
