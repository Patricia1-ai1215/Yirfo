import '../../domain/entities/reception_entities.dart';

class ReceptionQueueEntryModel extends ReceptionQueueEntry {
  const ReceptionQueueEntryModel({
    required super.id,
    required super.number,
    required super.status,
    required super.source,
    required super.patientName,
    required super.waitingMinutes,
    super.doctorId,
    super.doctorName,
    super.appointmentId,
  });

  factory ReceptionQueueEntryModel.fromJson(Map<String, dynamic> json) =>
      ReceptionQueueEntryModel(
        id: json['id']?.toString() ?? '',
        number: _int(json['number']),
        status: json['status']?.toString() ?? 'WAITING',
        source: json['source']?.toString() ?? 'APP',
        patientName: json['patientName']?.toString() ?? 'Patient',
        waitingMinutes: _waitingMinutes(json),
        doctorId: json['doctorId']?.toString(),
        doctorName: json['doctorName']?.toString(),
        appointmentId: json['appointmentId']?.toString(),
      );
}

class ReceptionDoctorModel extends ReceptionDoctor {
  const ReceptionDoctorModel({required super.id, required super.name});

  factory ReceptionDoctorModel.fromJson(Map<String, dynamic> json) =>
      ReceptionDoctorModel(
        id: json['id']?.toString() ?? '',
        name: json['fullName']?.toString() ?? 'Médecin',
      );
}

class ReceptionQueueStatsModel extends ReceptionQueueStats {
  const ReceptionQueueStatsModel({
    required super.day,
    required super.waiting,
    required super.inProgress,
    required super.doneToday,
    required super.longestWaitingMinutes,
    required super.avgConsultationMinutes,
    required super.queuePaused,
    super.pausedReason,
  });

  factory ReceptionQueueStatsModel.fromJson(Map<String, dynamic> json) =>
      ReceptionQueueStatsModel(
        day: json['day']?.toString() ?? '',
        waiting: _int(json['waiting']),
        inProgress: _int(json['inProgress']),
        doneToday: _int(json['doneToday']),
        longestWaitingMinutes: _int(json['longestWaitingMinutes']),
        avgConsultationMinutes: _int(json['avgConsultationMinutes']),
        queuePaused: json['queuePaused'] == true,
        pausedReason: json['pausedReason']?.toString(),
      );
}

class ReceptionQueueModel extends ReceptionQueue {
  const ReceptionQueueModel({
    required super.stats,
    required super.called,
    required super.waiting,
    required super.doctors,
  });
}

class ReceptionAppointmentModel extends ReceptionAppointment {
  const ReceptionAppointmentModel({
    required super.id,
    required super.date,
    required super.startTime,
    required super.endTime,
    required super.status,
    required super.patientName,
    required super.checkedIn,
    super.doctorName,
  });

  factory ReceptionAppointmentModel.fromJson(Map<String, dynamic> json) =>
      ReceptionAppointmentModel(
        id: json['id']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
        startTime: json['startTime']?.toString() ?? '',
        endTime: json['endTime']?.toString() ?? '',
        status: json['status']?.toString() ?? 'BOOKED',
        patientName: json['patientName']?.toString() ?? 'Patient',
        checkedIn: json['checkedIn'] == true,
        doctorName: json['doctorName']?.toString(),
      );
}

int _int(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

int _waitingMinutes(Map<String, dynamic> json) {
  final explicit = json['waitingMinutes'];
  if (explicit != null) return _int(explicit);
  final started = DateTime.tryParse(
    (json['calledAt'] ?? json['createdAt'])?.toString() ?? '',
  );
  if (started == null) return 0;
  return DateTime.now().difference(started).inMinutes.clamp(0, 1440).toInt();
}
