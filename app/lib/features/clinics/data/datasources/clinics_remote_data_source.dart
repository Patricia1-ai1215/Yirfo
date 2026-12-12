import 'package:dio/dio.dart';

import '../models/clinic_model.dart';

class ClinicsRemoteDataSource {
  ClinicsRemoteDataSource(this._dio);

  final Dio _dio;

  Future<({List<ClinicModel> clinics, int page, int pages})> fetchClinics({
    required String query,
    required int page,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics',
      queryParameters: {
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'page': page,
        'limit': 5,
      },
    );
    final body = response.data ?? const <String, dynamic>{};
    final rawItems = body['data'];
    final meta = body['meta'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ClinicModel.fromJson)
              .toList(growable: false)
        : const <ClinicModel>[];
    final pagination = meta is Map<String, dynamic>
        ? meta
        : const <String, dynamic>{};
    return (
      clinics: items,
      page: _asInt(pagination['page'], page),
      pages: _asInt(pagination['pages'], page),
    );
  }

  Future<ClinicModel> fetchClinicByCode(String code) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics/by-code/${Uri.encodeComponent(code.trim())}',
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('The server returned an invalid clinic.');
    }
    return ClinicModel.fromJson(data);
  }

  int _asInt(Object? value, int fallback) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? fallback;
}
