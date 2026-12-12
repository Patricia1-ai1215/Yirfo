import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/clinic.dart';
import '../../domain/repositories/clinics_repository.dart';
import '../datasources/clinics_remote_data_source.dart';

class ClinicsRepositoryImpl implements ClinicsRepository {
  ClinicsRepositoryImpl(this._remoteDataSource);

  final ClinicsRemoteDataSource _remoteDataSource;

  @override
  Future<Result<ClinicPage>> getClinics({
    required String query,
    required int page,
  }) async {
    try {
      final result = await _remoteDataSource.fetchClinics(
        query: query,
        page: page,
      );
      return Success(
        ClinicPage(
          items: result.clinics,
          page: result.page,
          pages: result.pages,
        ),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Future<Result<Clinic>> getClinicByCode(String code) async {
    try {
      return Success(await _remoteDataSource.fetchClinicByCode(code));
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    }
  }
}
