import 'package:equatable/equatable.dart';

class OnboardedClinic extends Equatable {
  const OnboardedClinic({
    required this.id,
    required this.name,
    required this.city,
    required this.code,
    required this.status,
  });

  final String id;
  final String name;
  final String city;
  final String code;
  final String status;

  @override
  List<Object?> get props => [id, name, city, code, status];
}
