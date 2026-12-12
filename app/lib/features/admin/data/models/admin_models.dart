import '../../domain/entities/admin_entities.dart';

class AdminStaffMemberModel extends AdminStaffMember {
  const AdminStaffMemberModel({
    required super.id,
    required super.name,
    required super.email,
    required super.role,
    required super.isActive,
    required super.isOwner,
  });

  factory AdminStaffMemberModel.fromJson(Map<String, dynamic> json) =>
      AdminStaffMemberModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        role: json['role']?.toString() ?? 'RECEPTIONIST',
        isActive: json['isActive'] == true,
        isOwner: json['isOwner'] == true,
      );
}

class AdminOverviewModel extends AdminOverview {
  const AdminOverviewModel({
    required super.doctors,
    required super.staff,
    required super.patientsToday,
    required super.clinicStatus,
    required super.queuePaused,
  });

  factory AdminOverviewModel.fromJson(Map<String, dynamic> json) =>
      AdminOverviewModel(
        doctors: _int(json['doctors']),
        staff: _int(json['staff']),
        patientsToday: _int(json['patientsToday']),
        clinicStatus: _map(json['clinic'])['status']?.toString() ?? 'ACTIVE',
        queuePaused: _map(json['clinic'])['queuePaused'] == true,
      );
}

class CreatedStaffAccountModel extends CreatedStaffAccount {
  const CreatedStaffAccountModel({
    required super.user,
    required super.temporaryPassword,
  });

  factory CreatedStaffAccountModel.fromJson(Map<String, dynamic> json) =>
      CreatedStaffAccountModel(
        user: AdminStaffMemberModel.fromJson(_map(json['user'])),
        temporaryPassword: json['temporaryPassword']?.toString() ?? '',
      );
}

class AdminStaffInvitationModel extends AdminStaffInvitation {
  const AdminStaffInvitationModel({
    required super.email,
    required super.role,
    required super.token,
    required super.expiresAt,
  });

  factory AdminStaffInvitationModel.fromJson(Map<String, dynamic> json) {
    final expiresAt = DateTime.tryParse(json['expiresAt']?.toString() ?? '');
    if (expiresAt == null || (json['token']?.toString() ?? '').isEmpty) {
      throw const FormatException('Réponse d’invitation invalide.');
    }
    return AdminStaffInvitationModel(
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      token: json['token'].toString(),
      expiresAt: expiresAt,
    );
  }
}

class AdminClinicProfileModel extends AdminClinicProfile {
  const AdminClinicProfileModel({
    required super.id,
    required super.name,
    required super.address,
    required super.city,
    required super.code,
    required super.status,
    required super.isListed,
    super.phone,
    super.timezone,
    super.openingHours,
  });

  factory AdminClinicProfileModel.fromJson(Map<String, dynamic> json) =>
      AdminClinicProfileModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        code: json['code']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        isListed: json['isListed'] == true,
        phone: json['phone']?.toString(),
        timezone: json['timezone']?.toString() ?? 'Africa/Ouagadougou',
        openingHours: _list(json['openingHours'])
            .map(
              (item) => AdminOpeningHours(
                weekday: _int(item['weekday']),
                open: item['open']?.toString() ?? '',
                close: item['close']?.toString() ?? '',
              ),
            )
            .toList(growable: false),
      );
}

class AdminDoctorScheduleModel extends AdminDoctorSchedule {
  const AdminDoctorScheduleModel({
    required super.id,
    required super.fullName,
    required super.speciality,
    required super.slotMinutes,
    required super.schedule,
  });

  factory AdminDoctorScheduleModel.fromJson(Map<String, dynamic> json) =>
      AdminDoctorScheduleModel(
        id: json['id']?.toString() ?? '',
        fullName: json['fullName']?.toString() ?? '',
        speciality: json['speciality']?.toString() ?? '',
        slotMinutes: _int(json['slotMinutes']),
        schedule: _list(json['schedule'])
            .map(
              (item) => AdminScheduleWindow(
                weekday: _int(item['weekday']),
                start: item['start']?.toString() ?? '',
                end: item['end']?.toString() ?? '',
              ),
            )
            .toList(growable: false),
      );
}

class AdminAuditEntryModel extends AdminAuditEntry {
  const AdminAuditEntryModel({
    required super.id,
    required super.action,
    required super.at,
    super.actorName,
    super.actorRole,
  });

  factory AdminAuditEntryModel.fromJson(Map<String, dynamic> json) {
    final by = _map(json['by']);
    return AdminAuditEntryModel(
      id: json['id']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      at: DateTime.tryParse(json['at']?.toString() ?? ''),
      actorName: by['name']?.toString(),
      actorRole: by['role']?.toString(),
    );
  }
}

Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

List<Map<String, dynamic>> _list(Object? value) => value is List
    ? value.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];

int _int(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
