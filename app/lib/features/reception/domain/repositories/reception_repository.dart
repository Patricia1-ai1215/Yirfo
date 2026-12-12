import '../../../../core/result/result.dart';
import '../entities/reception_entities.dart';

abstract interface class ReceptionRepository {
  Future<Result<ReceptionQueue>> getQueue(String clinicId);

  Future<Result<void>> callNext({required String clinicId, String? doctorId});

  Future<Result<void>> createWalkIn({
    required String clinicId,
    required String fullName,
    String? phone,
  });

  Future<Result<void>> setQueuePause({
    required String clinicId,
    required bool paused,
    String? reason,
  });

  Future<Result<List<ReceptionAppointment>>> getArrivals(String clinicId);

  Future<Result<void>> checkInAppointment({
    required String clinicId,
    required String appointmentId,
  });

  Future<Result<void>> checkInQr({
    required String clinicId,
    required String token,
  });
}
