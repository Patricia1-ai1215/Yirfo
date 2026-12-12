import 'package:equatable/equatable.dart';

class ReceptionDoctor extends Equatable {
  const ReceptionDoctor({required this.id, required this.name});
  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class ReceptionQueueEntry extends Equatable {
  const ReceptionQueueEntry({
    required this.id,
    required this.number,
    required this.status,
    required this.source,
    required this.patientName,
    required this.waitingMinutes,
    this.doctorId,
    this.doctorName,
    this.appointmentId,
  });

  final String id;
  final int number;
  final String status;
  final String source;
  final String patientName;
  final int waitingMinutes;
  final String? doctorId;
  final String? doctorName;
  final String? appointmentId;

  String get displayNumber => 'Q-${number.toString().padLeft(3, '0')}';

  @override
  List<Object?> get props => [
    id,
    number,
    status,
    source,
    patientName,
    waitingMinutes,
    doctorId,
    doctorName,
    appointmentId,
  ];
}

class ReceptionQueueStats extends Equatable {
  const ReceptionQueueStats({
    required this.day,
    required this.waiting,
    required this.inProgress,
    required this.doneToday,
    required this.longestWaitingMinutes,
    required this.avgConsultationMinutes,
    required this.queuePaused,
    this.pausedReason,
  });

  final String day;
  final int waiting;
  final int inProgress;
  final int doneToday;
  final int longestWaitingMinutes;
  final int avgConsultationMinutes;
  final bool queuePaused;
  final String? pausedReason;

  @override
  List<Object?> get props => [
    day,
    waiting,
    inProgress,
    doneToday,
    longestWaitingMinutes,
    avgConsultationMinutes,
    queuePaused,
    pausedReason,
  ];
}

class ReceptionQueue extends Equatable {
  const ReceptionQueue({
    required this.stats,
    required this.called,
    required this.waiting,
    required this.doctors,
  });

  final ReceptionQueueStats stats;
  final List<ReceptionQueueEntry> called;
  final List<ReceptionQueueEntry> waiting;
  final List<ReceptionDoctor> doctors;

  @override
  List<Object?> get props => [stats, called, waiting, doctors];
}

class ReceptionAppointment extends Equatable {
  const ReceptionAppointment({
    required this.id,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.patientName,
    required this.checkedIn,
    this.doctorName,
  });

  final String id;
  final String date;
  final String startTime;
  final String endTime;
  final String status;
  final String patientName;
  final bool checkedIn;
  final String? doctorName;

  @override
  List<Object?> get props => [
    id,
    date,
    startTime,
    endTime,
    status,
    patientName,
    checkedIn,
    doctorName,
  ];
}
