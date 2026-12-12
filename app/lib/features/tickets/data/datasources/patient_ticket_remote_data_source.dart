import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/patient_ticket_model.dart';

class PatientTicketRemoteDataSource {
  PatientTicketRemoteDataSource(this._dio);

  final Dio _dio;

  Future<PatientTicketModel> activate(String clinicId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/clinics/$clinicId/tickets',
    );
    return PatientTicketModel.fromJson(_data(response.data));
  }

  Future<PatientTicketModel> getActive({String? clinicId}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/tickets/me',
      queryParameters: {
        if (clinicId != null && clinicId.isNotEmpty) 'clinicId': clinicId,
      },
    );
    return PatientTicketModel.fromJson(_data(response.data));
  }

  Stream<PatientTicketModel?> watchActiveSse({String? clinicId}) async* {
    final cancelToken = CancelToken();
    try {
      final response = await _dio.get<ResponseBody>(
        '/tickets/me/stream',
        queryParameters: {
          if (clinicId != null && clinicId.isNotEmpty) 'clinicId': clinicId,
        },
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: Duration.zero,
          headers: const {'Accept': 'text/event-stream'},
        ),
      );
      final body = response.data;
      if (body == null) {
        throw const FormatException(
          'The server returned an empty ticket stream.',
        );
      }

      var eventName = 'message';
      final eventData = StringBuffer();
      await for (final line
          in utf8.decoder.bind(body.stream).transform(const LineSplitter())) {
        if (line.isEmpty) {
          if (eventData.isNotEmpty) {
            final payload = eventData.toString();
            if (eventName == 'closed') {
              yield null;
              return;
            }
            if (eventName == 'position') {
              final decoded = jsonDecode(payload);
              if (decoded is! Map) {
                throw const FormatException(
                  'The server returned an invalid ticket position.',
                );
              }
              yield PatientTicketModel.fromJson({
                ...Map<String, dynamic>.from(decoded),
                'clinicId': clinicId,
              });
            }
          }
          eventName = 'message';
          eventData.clear();
          continue;
        }
        if (line.startsWith(':')) continue;
        if (line.startsWith('event:')) {
          eventName = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          if (eventData.isNotEmpty) eventData.write('\n');
          eventData.write(line.substring(5).trimLeft());
        }
      }
    } finally {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('Ticket updates subscription ended.');
      }
    }
  }

  Future<void> cancel({String? clinicId}) async {
    await _dio.delete<void>(
      '/tickets/me',
      queryParameters: {
        if (clinicId != null && clinicId.isNotEmpty) 'clinicId': clinicId,
      },
    );
  }

  Map<String, dynamic> _data(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is Map<String, dynamic>) return data;
    throw const FormatException('The server returned an invalid ticket.');
  }
}
