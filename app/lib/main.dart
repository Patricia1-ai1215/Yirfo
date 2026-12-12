import 'core/ui/app_material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app.dart';
import 'core/di/injection_container.dart';
import 'features/appointments/presentation/bloc/patient_appointments_bloc.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/admin/presentation/bloc/admin_bloc.dart';
import 'features/onboarding/presentation/bloc/clinic_onboarding_bloc.dart';
import 'features/platform/presentation/bloc/platform_bloc.dart';
import 'features/clinics/presentation/bloc/clinics_bloc.dart';
import 'features/doctor/presentation/bloc/doctor_bloc.dart';
import 'features/reception/presentation/bloc/reception_bloc.dart';
import 'features/tickets/presentation/bloc/patient_ticket_bloc.dart';
import 'features/theme/presentation/theme_cubit.dart';
import 'features/theme/presentation/locale_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();

  final authBloc = getIt<AuthBloc>()..add(const AppStarted());
  final themeCubit = getIt<ThemeCubit>();
  final localeCubit = getIt<LocaleCubit>();

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<AdminBloc>(create: (_) => getIt<AdminBloc>()),
        BlocProvider<ClinicsBloc>(create: (_) => getIt<ClinicsBloc>()),
        BlocProvider<PatientAppointmentsBloc>(
          create: (_) => getIt<PatientAppointmentsBloc>(),
        ),
        BlocProvider<DoctorBloc>(create: (_) => getIt<DoctorBloc>()),
        BlocProvider<ReceptionBloc>(create: (_) => getIt<ReceptionBloc>()),
        BlocProvider<PatientTicketBloc>(
          create: (_) => getIt<PatientTicketBloc>(),
        ),
        BlocProvider<ClinicOnboardingBloc>(
          create: (_) => getIt<ClinicOnboardingBloc>(),
        ),
        BlocProvider<PlatformBloc>(create: (_) => getIt<PlatformBloc>()),
        BlocProvider<ThemeCubit>.value(value: themeCubit),
        BlocProvider<LocaleCubit>.value(value: localeCubit),
      ],
      child: YirfoApp(authBloc: authBloc),
    ),
  );
}
