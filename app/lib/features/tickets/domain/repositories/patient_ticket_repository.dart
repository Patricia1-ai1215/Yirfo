import '../../../../core/result/result.dart';
import '../entities/patient_ticket.dart';

abstract interface class PatientTicketRepository {
  Future<Result<PatientTicket>> activate(String clinicId);
  Future<Result<PatientTicket>> getActive({String? clinicId});
  Future<Result<void>> cancel({String? clinicId});
  Stream<Result<PatientTicket>> watchActive({String? clinicId});
}
