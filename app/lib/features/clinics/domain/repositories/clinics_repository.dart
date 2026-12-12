import '../../../../core/result/result.dart';
import '../entities/clinic.dart';

abstract interface class ClinicsRepository {
  Future<Result<ClinicPage>> getClinics({
    required String query,
    required int page,
  });
  Future<Result<Clinic>> getClinicByCode(String code);
}
