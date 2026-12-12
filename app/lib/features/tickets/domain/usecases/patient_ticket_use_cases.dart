import '../../../../core/result/result.dart';
import '../entities/patient_ticket.dart';
import '../repositories/patient_ticket_repository.dart';

class PatientTicketUseCases {
  const PatientTicketUseCases(this._repository);

  final PatientTicketRepository _repository;

  Future<Result<PatientTicket>> activate(String clinicId) =>
      _repository.activate(clinicId);

  Future<Result<PatientTicket>> getActive({String? clinicId}) =>
      _repository.getActive(clinicId: clinicId);

  Future<Result<void>> cancel({String? clinicId}) =>
      _repository.cancel(clinicId: clinicId);

  Stream<Result<PatientTicket>> watchActive({String? clinicId}) =>
      _repository.watchActive(clinicId: clinicId);
}
