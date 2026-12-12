import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/error/failure.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/clinics/domain/entities/clinic.dart';
import 'package:yirfo_health_queue/features/clinics/domain/usecases/get_clinics.dart';
import 'package:yirfo_health_queue/features/clinics/presentation/bloc/clinics_bloc.dart';

class MockGetClinics extends Mock implements GetClinics {}

void main() {
  late MockGetClinics getClinics;
  const clinicOne = Clinic(
    id: 'clinic-1',
    name: 'Clinique Wend-Panga',
    address: 'Avenue de la Santé',
    city: 'Ouagadougou',
  );
  const clinicTwo = Clinic(
    id: 'clinic-2',
    name: 'Centre médical Yennenga',
    address: 'Zone du Bois',
    city: 'Ouagadougou',
  );

  setUp(() => getClinics = MockGetClinics());

  blocTest<ClinicsBloc, ClinicsState>(
    'loads one page and appends the next page',
    setUp: () {
      when(() => getClinics(query: '', page: 1)).thenAnswer(
        (_) async =>
            const Success(ClinicPage(items: [clinicOne], page: 1, pages: 2)),
      );
      when(() => getClinics(query: '', page: 2)).thenAnswer(
        (_) async =>
            const Success(ClinicPage(items: [clinicTwo], page: 2, pages: 2)),
      );
    },
    build: () => ClinicsBloc(getClinics),
    act: (bloc) async {
      bloc.add(const ClinicsRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      bloc.add(const ClinicsNextPageRequested());
    },
    expect: () => [
      const ClinicsLoading(),
      const ClinicsLoaded(clinics: [clinicOne], query: '', page: 1, pages: 2),
      const ClinicsLoaded(
        clinics: [clinicOne],
        query: '',
        page: 1,
        pages: 2,
        loadingMore: true,
      ),
      const ClinicsLoaded(
        clinics: [clinicOne, clinicTwo],
        query: '',
        page: 2,
        pages: 2,
      ),
    ],
  );

  blocTest<ClinicsBloc, ClinicsState>(
    'exposes a retryable error state',
    setUp: () {
      when(() => getClinics(query: '', page: 1)).thenAnswer(
        (_) async =>
            const Failed(Failure(message: 'Connexion impossible. Réessayez.')),
      );
    },
    build: () => ClinicsBloc(getClinics),
    act: (bloc) => bloc.add(const ClinicsRequested()),
    expect: () => [
      const ClinicsLoading(),
      const ClinicsFailure(message: 'Connexion impossible. Réessayez.'),
    ],
  );

  blocTest<ClinicsBloc, ClinicsState>(
    'resolves a clinic by its short code',
    setUp: () {
      when(
        () => getClinics.byCode('ABC123'),
      ).thenAnswer((_) async => const Success(clinicOne));
    },
    build: () => ClinicsBloc(getClinics),
    act: (bloc) => bloc.add(const ClinicByCodeRequested('ABC123')),
    expect: () => [
      const ClinicByCodeLoading(),
      const ClinicByCodeLoaded(clinicOne),
    ],
  );

  blocTest<ClinicsBloc, ClinicsState>(
    'preserves the error code when a clinic code is not found',
    setUp: () {
      when(() => getClinics.byCode('ZZZ999')).thenAnswer(
        (_) async => const Failed(
          Failure(message: 'Clinic not found', code: 'NOT_FOUND'),
        ),
      );
    },
    build: () => ClinicsBloc(getClinics),
    act: (bloc) => bloc.add(const ClinicByCodeRequested('ZZZ999')),
    expect: () => [
      const ClinicByCodeLoading(),
      const ClinicByCodeFailure('Clinic not found', code: 'NOT_FOUND'),
    ],
  );
}
