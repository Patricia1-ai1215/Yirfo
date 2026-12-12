import '../../domain/entities/onboarded_clinic.dart';

class OnboardedClinicModel extends OnboardedClinic {
  const OnboardedClinicModel({
    required super.id,
    required super.name,
    required super.city,
    required super.code,
    required super.status,
  });

  factory OnboardedClinicModel.fromJson(Map<String, dynamic> json) {
    final clinic = json['clinic'];
    if (clinic is! Map<String, dynamic>) {
      throw const FormatException('Invalid clinic onboarding response.');
    }
    return OnboardedClinicModel(
      id: clinic['id']?.toString() ?? '',
      name: clinic['name']?.toString() ?? '',
      city: clinic['city']?.toString() ?? '',
      code: clinic['code']?.toString() ?? '',
      status: clinic['status']?.toString() ?? '',
    );
  }
}
