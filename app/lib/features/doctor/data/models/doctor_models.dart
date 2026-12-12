import '../../domain/entities/doctor_entities.dart';

class DoctorDayModel extends DoctorDay {
  const DoctorDayModel({
    required super.day,
    required super.summary,
    required super.items,
  });

  factory DoctorDayModel.fromJson(Map<String, dynamic> json) {
    final summary = _map(json['summary']);
    final rawItems = json['data'];
    return DoctorDayModel(
      day: json['day']?.toString() ?? '',
      summary: DoctorDaySummary(
        toSee: _int(summary['toSee']),
        seen: _int(summary['seen']),
        absent: _int(summary['absent']),
      ),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(DoctorDayItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class DoctorDayItemModel extends DoctorDayItem {
  const DoctorDayItemModel({
    required super.type,
    required super.id,
    required super.patientName,
    required super.source,
    required super.status,
    super.time,
    super.number,
  });

  factory DoctorDayItemModel.fromJson(Map<String, dynamic> json) =>
      DoctorDayItemModel(
        type: json['type']?.toString() ?? 'APPOINTMENT',
        id: json['id']?.toString() ?? '',
        patientName: json['patientName']?.toString() ?? 'Patient',
        source: json['source']?.toString() ?? 'APPOINTMENT',
        status: json['status']?.toString() ?? 'BOOKED',
        time: json['time']?.toString(),
        number: _nullableInt(json['number']),
      );
}

class DoctorBulkResultModel extends DoctorBulkResult {
  const DoctorBulkResultModel({
    required super.batchId,
    required super.updated,
    required super.failed,
  });

  factory DoctorBulkResultModel.fromJson(Map<String, dynamic> json) =>
      DoctorBulkResultModel(
        batchId: json['batchId']?.toString() ?? '',
        updated: _int(json['updated']),
        failed: _int(json['failed']),
      );
}

class DoctorHistoryModel extends DoctorHistory {
  const DoctorHistoryModel({required super.items, required super.summary});

  factory DoctorHistoryModel.fromJson({
    required Map<String, dynamic> body,
    required Map<String, dynamic> summaryJson,
  }) {
    final rawItems = body['data'];
    return DoctorHistoryModel(
      summary: DoctorHistorySummary(
        from: summaryJson['from']?.toString() ?? '',
        to: summaryJson['to']?.toString() ?? '',
        seen: _int(summaryJson['seen']),
        noShows: _int(summaryJson['noShows']),
        days: _int(summaryJson['days']),
        averagePerDay: _double(summaryJson['avgPerDay']),
      ),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(DoctorHistoryItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class DoctorHistoryItemModel extends DoctorHistoryItem {
  const DoctorHistoryItemModel({
    required super.date,
    required super.patientName,
    required super.type,
    required super.status,
    required super.clinicId,
    super.time,
    super.number,
  });

  factory DoctorHistoryItemModel.fromJson(Map<String, dynamic> json) =>
      DoctorHistoryItemModel(
        date: json['date']?.toString() ?? '',
        patientName: json['patientName']?.toString() ?? 'Patient',
        type: json['type']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        clinicId: json['clinicId']?.toString() ?? '',
        time: json['time']?.toString(),
        number: _nullableInt(json['number']),
      );
}

Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

int _int(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

int? _nullableInt(Object? value) => value == null ? null : _int(value);

double _double(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
