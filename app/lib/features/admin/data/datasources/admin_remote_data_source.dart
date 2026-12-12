import 'package:dio/dio.dart';

import '../../domain/entities/admin_entities.dart';
import '../models/admin_models.dart';

class AdminRemoteDataSource {
  AdminRemoteDataSource(this._dio);
  final Dio _dio;

  Future<AdminOverviewModel> fetchOverview() async {
    final response = await _dio.get<Map<String, dynamic>>('/admin/stats');
    return AdminOverviewModel.fromJson(_data(response.data));
  }

  Future<List<AdminStaffMemberModel>> fetchStaff() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/admin/users',
      queryParameters: const {'page': 1, 'limit': 50},
    );
    final rawItems = response.data?['data'];
    return rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .where((user) => user['role'] != 'PATIENT')
              .map(AdminStaffMemberModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  Future<CreatedStaffAccountModel> createStaff({
    required String name,
    required String email,
    required String role,
    String? phone,
    String? speciality,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/users',
      data: {
        'name': name,
        'email': email,
        'role': role,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (role == 'DOCTOR')
          'doctor': {
            'speciality': speciality,
            'slotMinutes': 20,
            'schedule': <Map<String, dynamic>>[],
          },
      },
    );
    return CreatedStaffAccountModel.fromJson(_data(response.data));
  }

  Future<AdminStaffInvitationModel> createStaffInvitation({
    required String email,
    required String role,
    String? speciality,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/staff-invitations',
      data: {
        'email': email.trim(),
        'role': role,
        if (role == 'DOCTOR')
          'doctor': {
            'speciality': speciality?.trim(),
            'slotMinutes': 20,
            'schedule': <Map<String, dynamic>>[],
          },
      },
    );
    return AdminStaffInvitationModel.fromJson(_data(response.data));
  }

  Future<AdminStaffMemberModel> setStaffActive({
    required String userId,
    required bool isActive,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/admin/users/$userId',
      data: {'isActive': isActive},
    );
    return AdminStaffMemberModel.fromJson(_data(response.data));
  }

  Future<AdminClinicProfileModel> fetchClinic() async {
    final response = await _dio.get<Map<String, dynamic>>('/admin/clinics/me');
    return AdminClinicProfileModel.fromJson(_data(response.data));
  }

  Future<AdminClinicProfileModel> updateClinic({
    required String name,
    required String address,
    required String city,
    required List<AdminOpeningHours> openingHours,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/admin/clinics/me',
      data: {
        'name': name.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'openingHours': openingHours
            .map(
              (hours) => {
                'weekday': hours.weekday,
                'open': hours.open,
                'close': hours.close,
              },
            )
            .toList(growable: false),
      },
    );
    return AdminClinicProfileModel.fromJson(_data(response.data));
  }

  Future<List<AdminDoctorScheduleModel>> fetchDoctors({
    required String clinicId,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics/$clinicId/doctors',
    );
    return _items(
      response.data,
    ).map(AdminDoctorScheduleModel.fromJson).toList(growable: false);
  }

  Future<AdminDoctorScheduleModel> updateDoctorSchedule({
    required String doctorId,
    required List<AdminScheduleWindow> schedule,
    required int slotMinutes,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/admin/doctors/$doctorId/schedule',
      data: {
        'slotMinutes': slotMinutes,
        'schedule': schedule
            .map(
              (window) => {
                'weekday': window.weekday,
                'start': window.start,
                'end': window.end,
              },
            )
            .toList(growable: false),
      },
    );
    return AdminDoctorScheduleModel.fromJson(_data(response.data));
  }

  Future<List<AdminAuditEntryModel>> fetchAuditLogs({String? action}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/admin/audit-logs',
      queryParameters: {
        'page': 1,
        'limit': 50,
        if (action != null && action.isNotEmpty) 'action': action,
      },
    );
    return _items(
      response.data,
    ).map(AdminAuditEntryModel.fromJson).toList(growable: false);
  }

  Map<String, dynamic> _data(Map<String, dynamic>? body) {
    final data = body?['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic>? body) {
    final data = body?['data'];
    return data is List
        ? data.whereType<Map<String, dynamic>>().toList(growable: false)
        : const [];
  }
}
