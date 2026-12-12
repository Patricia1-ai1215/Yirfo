import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/onboarded_clinic.dart';
import '../../domain/repositories/clinic_onboarding_repository.dart';
import '../datasources/clinic_onboarding_remote_data_source.dart';

class ClinicOnboardingRepositoryImpl implements ClinicOnboardingRepository {
  ClinicOnboardingRepositoryImpl(this._remote);

  final ClinicOnboardingRemoteDataSource _remote;

  @override
  Future<Result<OnboardedClinic>> onboard({
    required String clinicName,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    if (password != confirmPassword) {
      return const Failed(
        Failure(message: 'Les mots de passe ne correspondent pas.'),
      );
    }
    try {
      return Success(
        await _remote.onboard(
          clinicName: clinicName,
          city: city,
          address: address,
          phone: phone,
          adminName: adminName,
          email: email,
          password: password,
          confirmPassword: confirmPassword,
        ),
      );
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    }
  }
}
