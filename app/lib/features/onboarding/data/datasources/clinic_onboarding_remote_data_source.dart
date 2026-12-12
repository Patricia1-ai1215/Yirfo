import 'package:dio/dio.dart';

import '../models/onboarded_clinic_model.dart';

class ClinicOnboardingRemoteDataSource {
  ClinicOnboardingRemoteDataSource(this._dio);

  final Dio _dio;

  Future<OnboardedClinicModel> onboard({
    required String clinicName,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/onboarding/clinics',
      data: {
        'clinic': {
          'name': clinicName.trim(),
          'city': city.trim(),
          'address': address.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'timezone': 'Africa/Ouagadougou',
        },
        'admin': {
          'name': adminName.trim(),
          'email': email.trim(),
          'password': password,
          'confirmPassword': confirmPassword,
        },
      },
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid clinic onboarding response.');
    }
    return OnboardedClinicModel.fromJson(data);
  }
}
