import '../../../../core/result/result.dart';
import '../entities/clinic.dart';
import '../repositories/clinics_repository.dart';

class GetClinics {
  const GetClinics(this._repository);

  final ClinicsRepository _repository;

  Future<Result<ClinicPage>> call({required String query, required int page}) =>
      _repository.getClinics(query: query, page: page);

  Future<Result<Clinic>> byCode(String code) =>
      _repository.getClinicByCode(code);
}
