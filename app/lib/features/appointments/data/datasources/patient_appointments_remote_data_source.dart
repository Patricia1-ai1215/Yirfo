import 'package:dio/dio.dart';

import '../../../clinics/data/models/clinic_model.dart';
import '../models/appointment_models.dart';

class PatientAppointmentsRemoteDataSource {
  PatientAppointmentsRemoteDataSource(this._dio);

  final Dio _dio;

  Future<ClinicModel> fetchClinic(String clinicId) async {
    final response = await _dio.get<Map<String, dynamic>>('/clinics/$clinicId');
    return clinicModelFromJson(_data(response.data));
  }

  Future<List<ClinicDoctorModel>> fetchDoctors(String clinicId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics/$clinicId/doctors',
    );
    final items = response.data?['data'];
    return items is List
        ? items
              .whereType<Map<String, dynamic>>()
              .map(ClinicDoctorModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  Future<AppointmentSlotsModel> fetchSlots({
    required String clinicId,
    required String doctorId,
    required String date,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/clinics/$clinicId/doctors/$doctorId/slots',
      queryParameters: {'date': date},
    );
    final data = _data(response.data);
    final rawSlots = data['slots'];
    final slots = rawSlots is List
        ? rawSlots
              .whereType<Map<String, dynamic>>()
              .map(AppointmentSlotModel.fromJson)
              .toList(growable: false)
        : const <AppointmentSlotModel>[];
    return AppointmentSlotsModel(
      doctorId: data['doctorId']?.toString() ?? doctorId,
      date: data['date']?.toString() ?? date,
      slots: slots,
    );
  }

  Future<ClinicAppointmentModel> createAppointment({
    required String doctorId,
    required String date,
    required String startTime,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/appointments',
      data: {'doctorId': doctorId, 'date': date, 'startTime': startTime},
    );
    return ClinicAppointmentModel.fromJson(_data(response.data));
  }

  Future<List<ClinicAppointmentModel>> fetchMyAppointments() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/appointments/me',
      queryParameters: const {'page': 1, 'limit': 50},
    );
    final items = response.data?['data'];
    return items is List
        ? items
              .whereType<Map<String, dynamic>>()
              .map(ClinicAppointmentModel.fromJson)
              .toList(growable: false)
        : const [];
  }

  Future<AppointmentQrModel> fetchAppointmentQr(String appointmentId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/appointments/$appointmentId/qr',
    );
    return AppointmentQrModel.fromJson(_data(response.data));
  }

  Future<void> deleteAppointment(String appointmentId) async {
    await _dio.delete<void>('/appointments/$appointmentId');
  }

  Map<String, dynamic> _data(Map<String, dynamic>? body) {
    final data = body?['data'];
    return data is Map<String, dynamic> ? data : const <String, dynamic>{};
  }
}

class AppointmentSlotsModel {
  const AppointmentSlotsModel({
    required this.doctorId,
    required this.date,
    required this.slots,
  });

  final String doctorId;
  final String date;
  final List<AppointmentSlotModel> slots;
}
