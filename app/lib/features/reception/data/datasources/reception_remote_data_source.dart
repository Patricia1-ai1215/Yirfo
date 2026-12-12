import 'package:dio/dio.dart';

import '../models/reception_models.dart';

class ReceptionRemoteDataSource {
  ReceptionRemoteDataSource(this._dio);
  final Dio _dio;

  Future<ReceptionQueueModel> fetchQueue(String clinicId) async {
    final responses = await Future.wait([
      _dio.get<Map<String, dynamic>>(
        '/clinics/$clinicId/queue',
        queryParameters: const {'page': 1, 'limit': 50},
      ),
      _dio.get<Map<String, dynamic>>('/clinics/$clinicId/queue/stats'),
      _dio.get<Map<String, dynamic>>('/clinics/$clinicId/doctors'),
    ]);
    final rawEntries = responses[0].data?['data'];
    final entries = rawEntries is List
        ? rawEntries
              .whereType<Map<String, dynamic>>()
              .map(ReceptionQueueEntryModel.fromJson)
              .toList(growable: false)
        : const <ReceptionQueueEntryModel>[];
    final statsBody = responses[1].data?['data'];
    final stats = ReceptionQueueStatsModel.fromJson(
      statsBody is Map<String, dynamic> ? statsBody : const {},
    );
    final rawDoctors = responses[2].data?['data'];
    final doctors = rawDoctors is List
        ? rawDoctors
              .whereType<Map<String, dynamic>>()
              .map(ReceptionDoctorModel.fromJson)
              .toList(growable: false)
        : const <ReceptionDoctorModel>[];
    return ReceptionQueueModel(
      stats: stats,
      called: entries
          .where((entry) => entry.status == 'CALLED')
          .toList(growable: false),
      waiting: entries
          .where((entry) => entry.status == 'WAITING')
          .toList(growable: false),
      doctors: doctors,
    );
  }

  Future<void> callNext(String clinicId, String? doctorId) async {
    await _dio.post<Map<String, dynamic>>(
      '/clinics/$clinicId/queue/next',
      data: {if (doctorId != null && doctorId.isNotEmpty) 'doctorId': doctorId},
    );
  }

  Future<void> createWalkIn({
    required String clinicId,
    required String fullName,
    String? phone,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/clinics/$clinicId/tickets/walk-in',
      data: {
        'fullName': fullName,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
    );
  }

  Future<void> setQueuePause({
    required String clinicId,
    required bool paused,
    String? reason,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/clinics/$clinicId/queue',
      data: {
        'paused': paused,
        if (paused && reason != null && reason.trim().isNotEmpty)
          'reason': reason.trim(),
      },
    );
  }

  Future<List<ReceptionAppointmentModel>> fetchArrivals(String clinicId) async {
    final today = DateTime.now();
    final date =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics/$clinicId/appointments',
      queryParameters: {'date': date, 'page': 1, 'limit': 50},
    );
    final rawItems = response.data?['data'];
    return rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ReceptionAppointmentModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  Future<void> checkInAppointment({
    required String clinicId,
    required String appointmentId,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/clinics/$clinicId/appointments/$appointmentId/check-in',
    );
  }

  Future<void> checkInQr({
    required String clinicId,
    required String token,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/clinics/$clinicId/check-in/qr',
      data: {'token': token},
    );
  }
}
