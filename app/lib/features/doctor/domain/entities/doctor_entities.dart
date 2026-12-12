import 'package:equatable/equatable.dart';

class DoctorDayItem extends Equatable {
  const DoctorDayItem({
    required this.type,
    required this.id,
    required this.patientName,
    required this.source,
    required this.status,
    this.time,
    this.number,
  });

  final String type;
  final String id;
  final String patientName;
  final String source;
  final String status;
  final String? time;
  final int? number;

  String get selectionKey => '$type:$id';

  @override
  List<Object?> get props => [
    type,
    id,
    patientName,
    source,
    status,
    time,
    number,
  ];
}

class DoctorDaySummary extends Equatable {
  const DoctorDaySummary({
    required this.toSee,
    required this.seen,
    required this.absent,
  });

  final int toSee;
  final int seen;
  final int absent;

  @override
  List<Object?> get props => [toSee, seen, absent];
}

class DoctorDay extends Equatable {
  const DoctorDay({
    required this.day,
    required this.summary,
    required this.items,
  });

  final String day;
  final DoctorDaySummary summary;
  final List<DoctorDayItem> items;

  @override
  List<Object?> get props => [day, summary, items];
}

class DoctorStatusChange extends Equatable {
  const DoctorStatusChange({
    required this.type,
    required this.id,
    required this.status,
  });

  final String type;
  final String id;
  final String status;

  @override
  List<Object?> get props => [type, id, status];
}

class DoctorBulkResult extends Equatable {
  const DoctorBulkResult({
    required this.batchId,
    required this.updated,
    required this.failed,
  });

  final String batchId;
  final int updated;
  final int failed;

  @override
  List<Object?> get props => [batchId, updated, failed];
}

class DoctorHistoryItem extends Equatable {
  const DoctorHistoryItem({
    required this.date,
    required this.patientName,
    required this.type,
    required this.status,
    required this.clinicId,
    this.time,
    this.number,
  });

  final String date;
  final String patientName;
  final String type;
  final String status;
  final String clinicId;
  final String? time;
  final int? number;

  @override
  List<Object?> get props => [
    date,
    patientName,
    type,
    status,
    clinicId,
    time,
    number,
  ];
}

class DoctorHistorySummary extends Equatable {
  const DoctorHistorySummary({
    required this.from,
    required this.to,
    required this.seen,
    required this.noShows,
    required this.days,
    required this.averagePerDay,
  });

  final String from;
  final String to;
  final int seen;
  final int noShows;
  final int days;
  final double averagePerDay;

  @override
  List<Object?> get props => [from, to, seen, noShows, days, averagePerDay];
}

class DoctorHistory extends Equatable {
  const DoctorHistory({required this.items, required this.summary});

  final List<DoctorHistoryItem> items;
  final DoctorHistorySummary summary;

  @override
  List<Object?> get props => [items, summary];
}
