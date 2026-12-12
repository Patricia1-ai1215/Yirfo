import '../../../../core/result/result.dart';
import '../entities/onboarded_clinic.dart';

abstract interface class ClinicOnboardingRepository {
  Future<Result<OnboardedClinic>> onboard({
    required String clinicName,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String email,
    required String password,
    required String confirmPassword,
  });
}
