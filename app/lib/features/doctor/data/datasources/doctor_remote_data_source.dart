import 'package:dio/dio.dart';

import '../models/doctor_models.dart';
import '../../domain/entities/doctor_entities.dart';

class DoctorRemoteDataSource {
  DoctorRemoteDataSource(this._dio);

  final Dio _dio;

  Future<DoctorDayModel> fetchToday() async {
    final response = await _dio.get<Map<String, dynamic>>('/doctors/me/today');
    return DoctorDayModel.fromJson(response.data ?? const {});
  }

  Future<DoctorBulkResultModel> updateStatuses(
    List<DoctorStatusChange> changes,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/doctors/me/today/status',
      data: {
        'items': [
          for (final change in changes)
            {'type': change.type, 'id': change.id, 'status': change.status},
        ],
      },
    );
    return DoctorBulkResultModel.fromJson(response.data ?? const {});
  }

  Future<void> undoBatch(String batchId) async {
    await _dio.post<void>('/doctors/me/status-batches/$batchId/undo');
  }

  Future<DoctorHistoryModel> fetchHistory({
    required String from,
    required String to,
    required String range,
  }) async {
    final responses = await Future.wait([
      _dio.get<Map<String, dynamic>>(
        '/doctors/me/history',
        queryParameters: {'from': from, 'to': to, 'page': 1, 'limit': 50},
      ),
      _dio.get<Map<String, dynamic>>(
        '/doctors/me/history/summary',
        queryParameters: {'range': range},
      ),
    ]);
    return DoctorHistoryModel.fromJson(
      body: responses[0].data ?? const {},
      summaryJson: responses[1].data ?? const {},
    );
  }
}
