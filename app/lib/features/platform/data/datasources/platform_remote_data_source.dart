import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/platform_models.dart';

class PlatformRemoteDataSource {
  PlatformRemoteDataSource(this._dio);
  final Dio _dio;

  Future<PlatformStatsModel> fetchStats() async {
    final response = await _dio.get<Map<String, dynamic>>('/platform/stats');
    return PlatformStatsModel.fromJson(_data(response.data));
  }

  Future<List<PlatformClinicModel>> fetchClinics({
    String? query,
    String? status,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/platform/clinics',
      queryParameters: {
        'page': 1,
        'limit': 50,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return _list(response.data);
  }

  Future<PlatformClinicModel> fetchClinic(String clinicId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/platform/clinics/$clinicId',
    );
    return PlatformClinicModel.fromJson(_data(response.data));
  }

  Future<PlatformClinicCreationModel> createClinic({
    required String name,
    required String city,
    required String address,
    String? phone,
    required String adminName,
    required String adminEmail,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/platform/clinics',
      data: {
        'clinic': {
          'name': name.trim(),
          'city': city.trim(),
          'address': address.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'timezone': 'Africa/Ouagadougou',
          'openingHours': const <Map<String, dynamic>>[],
          'avgConsultationMinutesDefault': 10,
        },
        'admin': {'name': adminName.trim(), 'email': adminEmail.trim()},
      },
    );
    return PlatformClinicCreationModel.fromJson(_data(response.data));
  }

  Future<void> uploadClinicLogo({
    required String clinicId,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final uploadResponse = await _dio.post<Map<String, dynamic>>(
      '/platform/clinics/$clinicId/images/upload-url',
      data: {
        'kind': 'LOGO',
        'contentType': contentType,
        'sizeBytes': bytes.length,
      },
    );
    final upload = _data(uploadResponse.data);
    final uploadUrl = upload['uploadUrl']?.toString();
    final key = upload['key']?.toString();
    if (uploadUrl == null || key == null) {
      throw const FormatException('Invalid clinic image upload response.');
    }

    await Dio().put<void>(
      uploadUrl,
      data: bytes,
      options: Options(headers: {'Content-Type': contentType}),
    );
    await _dio.post<Map<String, dynamic>>(
      '/platform/clinics/$clinicId/images/confirm',
      data: {'kind': 'LOGO', 'key': key},
    );
  }

  Future<PlatformClinicModel> updateClinicStatus({
    required String clinicId,
    required String status,
    String? reason,
  }) async {
    late final Response<Map<String, dynamic>> response;
    switch (status) {
      case 'ACTIVE':
        response = await _dio.post<Map<String, dynamic>>(
          '/platform/clinics/$clinicId/approve',
        );
      case 'SUSPENDED':
        response = await _dio.post<Map<String, dynamic>>(
          '/platform/clinics/$clinicId/suspend',
          data: {'reason': reason},
        );
      case 'REACTIVATE':
        response = await _dio.post<Map<String, dynamic>>(
          '/platform/clinics/$clinicId/reactivate',
        );
      default:
        throw ArgumentError.value(status, 'status', 'Unsupported status');
    }
    return PlatformClinicModel.fromJson(_data(response.data));
  }

  Future<List<PlatformAuditEntryModel>> fetchAuditLogs({String? action}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/platform/audit-logs',
      queryParameters: {
        'page': 1,
        'limit': 50,
        if (action != null && action.isNotEmpty) 'action': action,
      },
    );
    final data = response.data?['data'];
    return data is List
        ? data
              .whereType<Map<String, dynamic>>()
              .map(PlatformAuditEntryModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  List<PlatformClinicModel> _list(Map<String, dynamic>? body) {
    final data = body?['data'];
    return data is List
        ? data
              .whereType<Map<String, dynamic>>()
              .map(PlatformClinicModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  Map<String, dynamic> _data(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is Map<String, dynamic>) return data;
    throw const FormatException('Invalid platform API response.');
  }
}
