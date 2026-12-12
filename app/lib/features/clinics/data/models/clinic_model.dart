import '../../domain/entities/clinic.dart';

class ClinicModel extends Clinic {
  const ClinicModel({
    required super.id,
    required super.name,
    required super.address,
    required super.city,
    super.phone,
    super.logoUrl,
    super.coverUrl,
    super.queuePaused,
  });

  factory ClinicModel.fromJson(Map<String, dynamic> json) => ClinicModel(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    address: json['address']?.toString() ?? '',
    city: json['city']?.toString() ?? '',
    phone: json['phone']?.toString(),
    logoUrl: json['logoUrl']?.toString(),
    coverUrl: json['coverUrl']?.toString(),
    queuePaused: json['queuePaused'] == true,
  );
}
