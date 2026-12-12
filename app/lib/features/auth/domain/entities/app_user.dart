import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.clinicId,
    this.doctorId,
    this.mustChangePassword = false,
    this.isOwner = false,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? clinicId;
  final String? doctorId;
  final bool mustChangePassword;
  final bool isOwner;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    role: json['role']?.toString() ?? 'PATIENT',
    phone: json['phone']?.toString(),
    clinicId: json['clinicId']?.toString(),
    doctorId: json['doctorId']?.toString(),
    mustChangePassword: json['mustChangePassword'] == true,
    isOwner: json['isOwner'] == true,
  );

  AppUser copyWith({
    String? name,
    String? phone,
    bool clearPhone = false,
    bool? mustChangePassword,
  }) => AppUser(
    id: id,
    name: name ?? this.name,
    email: email,
    role: role,
    phone: clearPhone ? null : phone ?? this.phone,
    clinicId: clinicId,
    doctorId: doctorId,
    mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    isOwner: isOwner,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    email,
    role,
    phone,
    clinicId,
    doctorId,
    mustChangePassword,
    isOwner,
  ];
}
