import 'package:equatable/equatable.dart';

class PlatformClinic extends Equatable {
  const PlatformClinic({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    required this.code,
    required this.status,
    this.statusReason,
    this.ownerName,
    this.ownerEmail,
    this.logoUrl,
  });

  final String id;
  final String name;
  final String city;
  final String address;
  final String code;
  final String status;
  final String? statusReason;
  final String? ownerName;
  final String? ownerEmail;
  final String? logoUrl;

  @override
  List<Object?> get props => [
    id,
    name,
    city,
    address,
    code,
    status,
    statusReason,
    ownerName,
    ownerEmail,
    logoUrl,
  ];
}

class PlatformStats extends Equatable {
  const PlatformStats({
    required this.active,
    required this.pending,
    required this.suspended,
    required this.total,
    this.latestPending = const [],
  });

  final int active;
  final int pending;
  final int suspended;
  final int total;
  final List<PlatformClinic> latestPending;

  @override
  List<Object?> get props => [active, pending, suspended, total, latestPending];
}

class PlatformAuditEntry extends Equatable {
  const PlatformAuditEntry({
    required this.id,
    required this.action,
    required this.at,
    this.actor,
  });

  final String id;
  final String action;
  final DateTime? at;
  final String? actor;

  @override
  List<Object?> get props => [id, action, at, actor];
}

class PlatformClinicCreation extends Equatable {
  const PlatformClinicCreation({
    required this.clinic,
    required this.temporaryPassword,
  });

  final PlatformClinic clinic;
  final String temporaryPassword;

  @override
  List<Object?> get props => [clinic, temporaryPassword];
}
