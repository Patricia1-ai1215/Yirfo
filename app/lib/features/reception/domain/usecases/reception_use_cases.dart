import '../../../../core/result/result.dart';
import '../entities/reception_entities.dart';
import '../repositories/reception_repository.dart';

class ReceptionUseCases {
  const ReceptionUseCases(this._repository);
  final ReceptionRepository _repository;

  Future<Result<ReceptionQueue>> getQueue(String clinicId) =>
      _repository.getQueue(clinicId);

  Future<Result<void>> callNext({required String clinicId, String? doctorId}) =>
      _repository.callNext(clinicId: clinicId, doctorId: doctorId);

  Future<Result<void>> createWalkIn({
    required String clinicId,
    required String fullName,
    String? phone,
  }) => _repository.createWalkIn(
    clinicId: clinicId,
    fullName: fullName,
    phone: phone,
  );

  Future<Result<void>> setQueuePause({
    required String clinicId,
    required bool paused,
    String? reason,
  }) => _repository.setQueuePause(
    clinicId: clinicId,
    paused: paused,
    reason: reason,
  );

  Future<Result<List<ReceptionAppointment>>> getArrivals(String clinicId) =>
      _repository.getArrivals(clinicId);

  Future<Result<void>> checkInAppointment({
    required String clinicId,
    required String appointmentId,
  }) => _repository.checkInAppointment(
    clinicId: clinicId,
    appointmentId: appointmentId,
  );

  Future<Result<void>> checkInQr({
    required String clinicId,
    required String token,
  }) => _repository.checkInQr(clinicId: clinicId, token: token);
}
