import 'package:equatable/equatable.dart';

class PatientTicket extends Equatable {
  const PatientTicket({
    required this.id,
    required this.day,
    required this.number,
    required this.status,
    required this.position,
    required this.ahead,
    required this.estimatedWaitMinutes,
    required this.updatedAt,
    this.clinicId,
  });

  final String id;
  final String? clinicId;
  final String day;
  final int number;
  final String status;
  final int position;
  final int ahead;
  final int estimatedWaitMinutes;
  final DateTime? updatedAt;

  bool get isCalled => status == 'CALLED';

  @override
  List<Object?> get props => [
    id,
    clinicId,
    day,
    number,
    status,
    position,
    ahead,
    estimatedWaitMinutes,
    updatedAt,
  ];
}
