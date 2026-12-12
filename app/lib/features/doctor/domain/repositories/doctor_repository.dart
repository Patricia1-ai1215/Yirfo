import '../../../../core/result/result.dart';
import '../entities/doctor_entities.dart';

abstract interface class DoctorRepository {
  Future<Result<DoctorDay>> getToday();

  Future<Result<DoctorBulkResult>> updateStatuses(
    List<DoctorStatusChange> changes,
  );

  Future<Result<void>> undoBatch(String batchId);

  Future<Result<DoctorHistory>> getHistory({
    required String from,
    required String to,
    required String range,
  });
}
