import 'package:equatable/equatable.dart';

class AdminStaffMember extends Equatable {
  const AdminStaffMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    required this.isOwner,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final bool isActive;
  final bool isOwner;

  @override
  List<Object?> get props => [id, name, email, role, isActive, isOwner];
}

class AdminOverview extends Equatable {
  const AdminOverview({
    required this.doctors,
    required this.staff,
    required this.patientsToday,
    required this.clinicStatus,
    required this.queuePaused,
  });

  final int doctors;
  final int staff;
  final int patientsToday;
  final String clinicStatus;
  final bool queuePaused;

  @override
  List<Object?> get props => [
    doctors,
    staff,
    patientsToday,
    clinicStatus,
    queuePaused,
  ];
}

class CreatedStaffAccount extends Equatable {
  const CreatedStaffAccount({
    required this.user,
    required this.temporaryPassword,
  });

  final AdminStaffMember user;
  final String temporaryPassword;

  @override
  List<Object?> get props => [user, temporaryPassword];
}

class AdminStaffInvitation extends Equatable {
  const AdminStaffInvitation({
    required this.email,
    required this.role,
    required this.token,
    required this.expiresAt,
  });

  final String email;
  final String role;
  final String token;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [email, role, token, expiresAt];
}

class AdminOpeningHours extends Equatable {
  const AdminOpeningHours({
    required this.weekday,
    required this.open,
    required this.close,
  });

  final int weekday;
  final String open;
  final String close;

  @override
  List<Object?> get props => [weekday, open, close];
}

class AdminClinicProfile extends Equatable {
  const AdminClinicProfile({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.code,
    required this.status,
    required this.isListed,
    this.phone,
    this.timezone = 'Africa/Ouagadougou',
    this.openingHours = const [],
  });

  final String id;
  final String name;
  final String address;
  final String city;
  final String code;
  final String status;
  final bool isListed;
  final String? phone;
  final String timezone;
  final List<AdminOpeningHours> openingHours;

  @override
  List<Object?> get props => [
    id,
    name,
    address,
    city,
    code,
    status,
    isListed,
    phone,
    timezone,
    openingHours,
  ];
}

class AdminScheduleWindow extends Equatable {
  const AdminScheduleWindow({
    required this.weekday,
    required this.start,
    required this.end,
  });

  final int weekday;
  final String start;
  final String end;

  @override
  List<Object?> get props => [weekday, start, end];
}

class AdminDoctorSchedule extends Equatable {
  const AdminDoctorSchedule({
    required this.id,
    required this.fullName,
    required this.speciality,
    required this.slotMinutes,
    required this.schedule,
  });

  final String id;
  final String fullName;
  final String speciality;
  final int slotMinutes;
  final List<AdminScheduleWindow> schedule;

  @override
  List<Object?> get props => [id, fullName, speciality, slotMinutes, schedule];
}

class AdminAuditEntry extends Equatable {
  const AdminAuditEntry({
    required this.id,
    required this.action,
    required this.at,
    this.actorName,
    this.actorRole,
  });

  final String id;
  final String action;
  final DateTime? at;
  final String? actorName;
  final String? actorRole;

  @override
  List<Object?> get props => [id, action, at, actorName, actorRole];
}
