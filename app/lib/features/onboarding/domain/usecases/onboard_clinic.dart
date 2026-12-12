import '../../../../core/result/result.dart';
import '../entities/onboarded_clinic.dart';
import '../repositories/clinic_onboarding_repository.dart';

class OnboardClinic {
  const OnboardClinic(this._repository);

  final ClinicOnboardingRepository _repository;

  Future<Result<OnboardedClinic>> call({
    required String clinicName,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String email,
    required String password,
    required String confirmPassword,
  }) => _repository.onboard(
    clinicName: clinicName,
    city: city,
    address: address,
    phone: phone,
    adminName: adminName,
    email: email,
    password: password,
    confirmPassword: confirmPassword,
  );
}
