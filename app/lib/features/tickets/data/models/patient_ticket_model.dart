import '../../domain/entities/patient_ticket.dart';

class PatientTicketModel extends PatientTicket {
  const PatientTicketModel({
    required super.id,
    required super.day,
    required super.number,
    required super.status,
    required super.position,
    required super.ahead,
    required super.estimatedWaitMinutes,
    required super.updatedAt,
    super.clinicId,
  });

  factory PatientTicketModel.fromJson(Map<String, dynamic> json) =>
      PatientTicketModel(
        id: _string(json['ticketId'] ?? json['id']),
        clinicId: json['clinicId']?.toString(),
        day: _string(json['day']),
        number: _int(json['number']),
        status: _string(json['status']),
        position: _int(json['position']),
        ahead: _int(json['ahead']),
        estimatedWaitMinutes: _int(json['estimatedWaitMinutes']),
        updatedAt: DateTime.tryParse(_string(json['updatedAt'])),
      );

  static String _string(Object? value) => value?.toString() ?? '';

  static int _int(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
}
