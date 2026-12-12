import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yirfo_health_queue/core/ui/app_material.dart';
import 'package:yirfo_health_queue/core/result/result.dart';
import 'package:yirfo_health_queue/features/auth/domain/entities/app_user.dart';
import 'package:yirfo_health_queue/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:yirfo_health_queue/features/clinics/domain/entities/clinic.dart';
import 'package:yirfo_health_queue/features/clinics/domain/usecases/get_clinics.dart';
import 'package:yirfo_health_queue/features/clinics/presentation/bloc/clinics_bloc.dart';
import 'package:yirfo_health_queue/features/clinics/presentation/widgets/clinic_join_by_code_screen.dart';

class MockGetClinics extends Mock implements GetClinics {}

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late MockGetClinics getClinics;
  late MockAuthBloc authBloc;
  const patientState = Authenticated(
    AppUser(
      id: 'patient-1',
      name: 'Awa Kaboré',
      email: 'awa@example.test',
      role: 'PATIENT',
    ),
  );
  const clinic = Clinic(
    id: 'clinic-1',
    name: 'Clinique Wend-Panga',
    address: 'Avenue de la Santé',
    city: 'Ouagadougou',
  );

  setUp(() {
    getClinics = MockGetClinics();
    authBloc = MockAuthBloc();
    whenListen(
      authBloc,
      const Stream<AuthState>.empty(),
      initialState: patientState,
    );
  });

  testWidgets('looks up a clinic and continues to its booking details', (
    tester,
  ) async {
    when(
      () => getClinics.byCode('ABC123'),
    ).thenAnswer((_) async => const Success(clinic));
    final router = GoRouter(
      initialLocation: '/screens/m4',
      routes: [
        GoRoute(
          path: '/screens/m4',
          builder: (context, state) => const Scaffold(
            body: SingleChildScrollView(child: ClinicJoinByCodeScreen()),
          ),
        ),
        GoRoute(
          path: '/screens/p3',
          builder: (context, state) => Scaffold(
            body: Text('Clinic ${state.uri.queryParameters['clinicId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider(create: (_) => ClinicsBloc(getClinics)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('clinic-code-field')),
      'abc123',
    );
    await tester.tap(find.byKey(const ValueKey('lookup-clinic')));
    await tester.pumpAndSettle();

    expect(find.text('Clinique Wend-Panga trouvée'), findsOneWidget);
    expect(find.text('Ouagadougou · Avenue de la Santé'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('continue-to-clinic')));
    await tester.pumpAndSettle();

    expect(find.text('Clinic clinic-1'), findsOneWidget);
  });

  testWidgets('rejects a code that is not six characters', (tester) async {
    final router = GoRouter(
      initialLocation: '/screens/m4',
      routes: [
        GoRoute(
          path: '/screens/m4',
          builder: (context, state) => const Scaffold(
            body: SingleChildScrollView(child: ClinicJoinByCodeScreen()),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider(create: (_) => ClinicsBloc(getClinics)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('clinic-code-field')),
      'ABC',
    );
    await tester.tap(find.byKey(const ValueKey('lookup-clinic')));
    await tester.pump();

    expect(
      find.text('Saisissez un code clinique de 6 caractères.'),
      findsOneWidget,
    );
    verifyNever(() => getClinics.byCode(any()));
  });

  test('extracts a clinic code from raw values and QR URLs', () {
    expect(clinicCodeFromQrValue('abc123'), 'ABC123');
    expect(
      clinicCodeFromQrValue('https://yirfo.example/clinics/by-code/abc123'),
      'ABC123',
    );
    expect(
      clinicCodeFromQrValue('https://yirfo.example/join?clinicCode=abc123'),
      'ABC123',
    );
    expect(clinicCodeFromQrValue('not a clinic QR'), isNull);
  });

  testWidgets(
    'submits a staff invitation token through the authenticated flow',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/screens/m4',
        routes: [
          GoRoute(
            path: '/screens/m4',
            builder: (context, state) => const Scaffold(
              body: SingleChildScrollView(child: ClinicJoinByCodeScreen()),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider(create: (_) => ClinicsBloc(getClinics)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-invitation-token-field')),
        'invitation-token-value',
      );
      await tester.tap(find.byKey(const ValueKey('accept-staff-invitation')));
      await tester.pump();

      verify(
        () => authBloc.add(
          const StaffInvitationAcceptanceRequested('invitation-token-value'),
        ),
      ).called(1);
    },
  );
}
