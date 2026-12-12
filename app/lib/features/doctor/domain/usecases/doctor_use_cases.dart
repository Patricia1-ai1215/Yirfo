import '../../../../core/result/result.dart';
import '../entities/doctor_entities.dart';
import '../repositories/doctor_repository.dart';

class DoctorUseCases {
  const DoctorUseCases(this._repository);

  final DoctorRepository _repository;

  Future<Result<DoctorDay>> getToday() => _repository.getToday();

  Future<Result<DoctorBulkResult>> updateStatuses(
    List<DoctorStatusChange> changes,
  ) => _repository.updateStatuses(changes);

  Future<Result<void>> undoBatch(String batchId) =>
      _repository.undoBatch(batchId);

  Future<Result<DoctorHistory>> getHistory({
    required String from,
    required String to,
    required String range,
  }) => _repository.getHistory(from: from, to: to, range: range);
}
