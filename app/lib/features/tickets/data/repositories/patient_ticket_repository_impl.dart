import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/failure_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/patient_ticket.dart';
import '../../domain/repositories/patient_ticket_repository.dart';
import '../datasources/patient_ticket_remote_data_source.dart';

class PatientTicketRepositoryImpl implements PatientTicketRepository {
  PatientTicketRepositoryImpl(this._remote);

  final PatientTicketRemoteDataSource _remote;
  static const _pollInterval = Duration(seconds: 5);

  @override
  Future<Result<PatientTicket>> activate(String clinicId) async {
    try {
      return Success(await _remote.activate(clinicId));
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    }
  }

  @override
  Future<Result<PatientTicket>> getActive({String? clinicId}) async {
    try {
      return Success(await _remote.getActive(clinicId: clinicId));
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    } on FormatException catch (error) {
      return Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
    }
  }

  @override
  Future<Result<void>> cancel({String? clinicId}) async {
    try {
      await _remote.cancel(clinicId: clinicId);
      return const Success(null);
    } on DioException catch (error) {
      return Failed(mapDioFailure(error));
    }
  }

  @override
  Stream<Result<PatientTicket>> watchActive({String? clinicId}) async* {
    if (kIsWeb) {
      while (true) {
        try {
          yield Success(await _remote.getActive(clinicId: clinicId));
        } on DioException catch (error) {
          final failure = mapDioFailure(error);
          yield Failed(failure);
          if (failure.code == 'NO_ACTIVE_TICKET') return;
        } on FormatException catch (error) {
          yield Failed(
            Failure(message: error.message, code: 'INVALID_RESPONSE'),
          );
        }
        await Future<void>.delayed(_pollInterval);
      }
    }

    var retryDelay = const Duration(seconds: 1);
    while (true) {
      try {
        await for (final ticket in _remote.watchActiveSse(clinicId: clinicId)) {
          if (ticket == null) {
            yield const Failed(
              Failure(
                message: 'Aucun ticket actif n’a été trouvé.',
                code: 'NO_ACTIVE_TICKET',
              ),
            );
            return;
          }
          yield Success(ticket);
          retryDelay = const Duration(seconds: 1);
        }
        yield const Failed(
          Failure(
            message: 'Le suivi en direct a été interrompu.',
            code: 'STREAM_DISCONNECTED',
          ),
        );
      } on DioException catch (error) {
        final failure = mapDioFailure(error);
        yield Failed(failure);
        if (failure.code == 'NO_ACTIVE_TICKET') return;
      } on FormatException catch (error) {
        yield Failed(Failure(message: error.message, code: 'INVALID_RESPONSE'));
      }

      final retryAt = DateTime.now().add(retryDelay);
      while (DateTime.now().isBefore(retryAt)) {
        final remaining = retryAt.difference(DateTime.now());
        await Future<void>.delayed(
          remaining < _pollInterval ? remaining : _pollInterval,
        );
        try {
          yield Success(await _remote.getActive(clinicId: clinicId));
        } on DioException catch (error) {
          final failure = mapDioFailure(error);
          yield Failed(failure);
          if (failure.code == 'NO_ACTIVE_TICKET') return;
        } on FormatException catch (error) {
          yield Failed(
            Failure(message: error.message, code: 'INVALID_RESPONSE'),
          );
        }
      }
      retryDelay = Duration(
        seconds: retryDelay.inSeconds < 30 ? retryDelay.inSeconds * 2 : 30,
      );
    }
  }
}
