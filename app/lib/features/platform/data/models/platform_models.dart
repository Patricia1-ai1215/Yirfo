import '../../domain/entities/platform_entities.dart';

class PlatformClinicModel extends PlatformClinic {
  const PlatformClinicModel({
    required super.id,
    required super.name,
    required super.city,
    required super.address,
    required super.code,
    required super.status,
    super.statusReason,
    super.ownerName,
    super.ownerEmail,
    super.logoUrl,
  });

  factory PlatformClinicModel.fromJson(Map<String, dynamic> json) {
    final owner = json['owner'];
    final ownerMap = owner is Map<String, dynamic> ? owner : const {};
    return PlatformClinicModel(
      id: _text(json['id']),
      name: _text(json['name']),
      city: _text(json['city']),
      address: _text(json['address']),
      code: _text(json['code']),
      status: _text(json['status']),
      statusReason: json['statusReason']?.toString(),
      ownerName: ownerMap['name']?.toString(),
      ownerEmail: ownerMap['email']?.toString(),
      logoUrl: json['logoUrl']?.toString(),
    );
  }

  static String _text(Object? value) => value?.toString() ?? '';
}

class PlatformStatsModel extends PlatformStats {
  const PlatformStatsModel({
    required super.active,
    required super.pending,
    required super.suspended,
    required super.total,
    super.latestPending,
  });

  factory PlatformStatsModel.fromJson(Map<String, dynamic> json) {
    final clinics = json['clinics'];
    final counts = clinics is Map<String, dynamic> ? clinics : const {};
    final latest = json['latestPending'];
    return PlatformStatsModel(
      active: _int(counts['active']),
      pending: _int(counts['pending']),
      suspended: _int(counts['suspended']),
      total: _int(counts['total']),
      latestPending: latest is List
          ? latest
                .whereType<Map<String, dynamic>>()
                .map(PlatformClinicModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }

  static int _int(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
}

class PlatformAuditEntryModel extends PlatformAuditEntry {
  const PlatformAuditEntryModel({
    required super.id,
    required super.action,
    required super.at,
    super.actor,
  });

  factory PlatformAuditEntryModel.fromJson(Map<String, dynamic> json) {
    final by = json['by'];
    final actor = by is Map<String, dynamic> ? by['name']?.toString() : null;
    return PlatformAuditEntryModel(
      id: json['id']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      at: DateTime.tryParse(json['at']?.toString() ?? ''),
      actor: actor,
    );
  }
}

class PlatformClinicCreationModel extends PlatformClinicCreation {
  const PlatformClinicCreationModel({
    required super.clinic,
    required super.temporaryPassword,
  });

  factory PlatformClinicCreationModel.fromJson(Map<String, dynamic> json) {
    final clinic = json['clinic'];
    if (clinic is! Map<String, dynamic>) {
      throw const FormatException('Invalid platform clinic response.');
    }
    return PlatformClinicCreationModel(
      clinic: PlatformClinicModel.fromJson(clinic),
      temporaryPassword: json['temporaryPassword']?.toString() ?? '',
    );
  }
}
