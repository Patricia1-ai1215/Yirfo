import 'package:equatable/equatable.dart';

class Clinic extends Equatable {
  const Clinic({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    this.phone,
    this.logoUrl,
    this.coverUrl,
    this.queuePaused = false,
  });

  final String id;
  final String name;
  final String address;
  final String city;
  final String? phone;
  final String? logoUrl;
  final String? coverUrl;
  final bool queuePaused;

  @override
  List<Object?> get props => [
    id,
    name,
    address,
    city,
    phone,
    logoUrl,
    coverUrl,
    queuePaused,
  ];
}

class ClinicPage {
  const ClinicPage({
    required this.items,
    required this.page,
    required this.pages,
  });

  final List<Clinic> items;
  final int page;
  final int pages;

  bool get hasMore => page < pages;
}
