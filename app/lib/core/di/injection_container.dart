import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../storage/token_storage.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_use_cases.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/admin/data/datasources/admin_remote_data_source.dart';
import '../../features/admin/data/repositories/admin_repository_impl.dart';
import '../../features/admin/domain/repositories/admin_repository.dart';
import '../../features/admin/domain/usecases/admin_use_cases.dart';
import '../../features/admin/presentation/bloc/admin_bloc.dart';
import '../../features/appointments/data/datasources/patient_appointments_remote_data_source.dart';
import '../../features/appointments/data/repositories/patient_appointments_repository_impl.dart';
import '../../features/appointments/domain/repositories/patient_appointments_repository.dart';
import '../../features/appointments/domain/usecases/patient_appointment_use_cases.dart';
import '../../features/appointments/presentation/bloc/patient_appointments_bloc.dart';
import '../../features/clinics/data/datasources/clinics_remote_data_source.dart';
import '../../features/clinics/data/repositories/clinics_repository_impl.dart';
import '../../features/clinics/domain/repositories/clinics_repository.dart';
import '../../features/clinics/domain/usecases/get_clinics.dart';
import '../../features/clinics/presentation/bloc/clinics_bloc.dart';
import '../../features/doctor/data/datasources/doctor_remote_data_source.dart';
import '../../features/doctor/data/repositories/doctor_repository_impl.dart';
import '../../features/doctor/domain/repositories/doctor_repository.dart';
import '../../features/doctor/domain/usecases/doctor_use_cases.dart';
import '../../features/doctor/presentation/bloc/doctor_bloc.dart';
import '../../features/onboarding/data/datasources/clinic_onboarding_remote_data_source.dart';
import '../../features/onboarding/data/repositories/clinic_onboarding_repository_impl.dart';
import '../../features/onboarding/domain/repositories/clinic_onboarding_repository.dart';
import '../../features/onboarding/domain/usecases/onboard_clinic.dart';
import '../../features/onboarding/presentation/bloc/clinic_onboarding_bloc.dart';
import '../../features/platform/data/datasources/platform_remote_data_source.dart';
import '../../features/platform/data/repositories/platform_repository_impl.dart';
import '../../features/platform/domain/repositories/platform_repository.dart';
import '../../features/platform/domain/usecases/platform_use_cases.dart';
import '../../features/platform/presentation/bloc/platform_bloc.dart';
import '../../features/reception/data/datasources/reception_remote_data_source.dart';
import '../../features/reception/data/repositories/reception_repository_impl.dart';
import '../../features/reception/domain/repositories/reception_repository.dart';
import '../../features/reception/domain/usecases/reception_use_cases.dart';
import '../../features/reception/presentation/bloc/reception_bloc.dart';
import '../../features/tickets/data/datasources/patient_ticket_remote_data_source.dart';
import '../../features/tickets/data/repositories/patient_ticket_repository_impl.dart';
import '../../features/tickets/domain/repositories/patient_ticket_repository.dart';
import '../../features/tickets/domain/usecases/patient_ticket_use_cases.dart';
import '../../features/tickets/presentation/bloc/patient_ticket_bloc.dart';
import '../../features/theme/presentation/theme_cubit.dart';
import '../../features/theme/presentation/locale_cubit.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies() async {
  final preferences = await SharedPreferences.getInstance();
  getIt.registerSingleton<SharedPreferences>(preferences);
  getIt.registerLazySingleton<FlutterSecureStorage>(FlutterSecureStorage.new);
  getIt.registerLazySingleton<TokenStorage>(
    () => TokenStorage(getIt<FlutterSecureStorage>()),
  );
  getIt.registerLazySingleton<ApiClient>(
    () => ApiClient(getIt<TokenStorage>()),
  );
  getIt.registerLazySingleton<Dio>(() => getIt<ApiClient>().dio);
  getIt.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSource(getIt<Dio>(), getIt<TokenStorage>()),
  );
  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(getIt<AuthRemoteDataSource>()),
  );
  getIt.registerLazySingleton<ClinicsRemoteDataSource>(
    () => ClinicsRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<ClinicsRepository>(
    () => ClinicsRepositoryImpl(getIt<ClinicsRemoteDataSource>()),
  );
  getIt.registerLazySingleton<GetClinics>(
    () => GetClinics(getIt<ClinicsRepository>()),
  );
  getIt.registerFactory<ClinicsBloc>(() => ClinicsBloc(getIt<GetClinics>()));
  getIt.registerLazySingleton<AdminRemoteDataSource>(
    () => AdminRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<AdminRepository>(
    () => AdminRepositoryImpl(getIt<AdminRemoteDataSource>()),
  );
  getIt.registerLazySingleton<AdminUseCases>(
    () => AdminUseCases(getIt<AdminRepository>()),
  );
  getIt.registerFactory<AdminBloc>(() => AdminBloc(getIt<AdminUseCases>()));
  getIt.registerLazySingleton<PatientAppointmentsRemoteDataSource>(
    () => PatientAppointmentsRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<PatientAppointmentsRepository>(
    () => PatientAppointmentsRepositoryImpl(
      getIt<PatientAppointmentsRemoteDataSource>(),
    ),
  );
  getIt.registerLazySingleton<PatientAppointmentUseCases>(
    () => PatientAppointmentUseCases(getIt<PatientAppointmentsRepository>()),
  );
  getIt.registerFactory<PatientAppointmentsBloc>(
    () => PatientAppointmentsBloc(getIt<PatientAppointmentUseCases>()),
  );
  getIt.registerLazySingleton<DoctorRemoteDataSource>(
    () => DoctorRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<DoctorRepository>(
    () => DoctorRepositoryImpl(getIt<DoctorRemoteDataSource>()),
  );
  getIt.registerLazySingleton<DoctorUseCases>(
    () => DoctorUseCases(getIt<DoctorRepository>()),
  );
  getIt.registerFactory<DoctorBloc>(() => DoctorBloc(getIt<DoctorUseCases>()));
  getIt.registerLazySingleton<ReceptionRemoteDataSource>(
    () => ReceptionRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<ReceptionRepository>(
    () => ReceptionRepositoryImpl(getIt<ReceptionRemoteDataSource>()),
  );
  getIt.registerLazySingleton<ReceptionUseCases>(
    () => ReceptionUseCases(getIt<ReceptionRepository>()),
  );
  getIt.registerFactory<ReceptionBloc>(
    () => ReceptionBloc(getIt<ReceptionUseCases>()),
  );
  getIt.registerLazySingleton<PatientTicketRemoteDataSource>(
    () => PatientTicketRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<PatientTicketRepository>(
    () => PatientTicketRepositoryImpl(getIt<PatientTicketRemoteDataSource>()),
  );
  getIt.registerLazySingleton<PatientTicketUseCases>(
    () => PatientTicketUseCases(getIt<PatientTicketRepository>()),
  );
  getIt.registerFactory<PatientTicketBloc>(
    () => PatientTicketBloc(getIt<PatientTicketUseCases>()),
  );
  getIt.registerLazySingleton<ClinicOnboardingRemoteDataSource>(
    () => ClinicOnboardingRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<ClinicOnboardingRepository>(
    () => ClinicOnboardingRepositoryImpl(
      getIt<ClinicOnboardingRemoteDataSource>(),
    ),
  );
  getIt.registerLazySingleton<OnboardClinic>(
    () => OnboardClinic(getIt<ClinicOnboardingRepository>()),
  );
  getIt.registerFactory<ClinicOnboardingBloc>(
    () => ClinicOnboardingBloc(getIt<OnboardClinic>()),
  );
  getIt.registerLazySingleton<PlatformRemoteDataSource>(
    () => PlatformRemoteDataSource(getIt<Dio>()),
  );
  getIt.registerLazySingleton<PlatformRepository>(
    () => PlatformRepositoryImpl(getIt<PlatformRemoteDataSource>()),
  );
  getIt.registerLazySingleton<PlatformUseCases>(
    () => PlatformUseCases(getIt<PlatformRepository>()),
  );
  getIt.registerFactory<PlatformBloc>(
    () => PlatformBloc(getIt<PlatformUseCases>()),
  );
  getIt.registerLazySingleton<RestoreSession>(
    () => RestoreSession(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<SignIn>(() => SignIn(getIt<AuthRepository>()));
  getIt.registerLazySingleton<RegisterPatient>(
    () => RegisterPatient(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<AcceptStaffInvitation>(
    () => AcceptStaffInvitation(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<UpdateMyProfile>(
    () => UpdateMyProfile(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<RequestPasswordReset>(
    () => RequestPasswordReset(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<ResetPassword>(
    () => ResetPassword(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<ChangePassword>(
    () => ChangePassword(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<SignOut>(() => SignOut(getIt<AuthRepository>()));
  getIt.registerFactory<AuthBloc>(
    () => AuthBloc(
      restoreSession: getIt<RestoreSession>(),
      signIn: getIt<SignIn>(),
      registerPatient: getIt<RegisterPatient>(),
      acceptStaffInvitation: getIt<AcceptStaffInvitation>(),
      updateMyProfile: getIt<UpdateMyProfile>(),
      requestPasswordReset: getIt<RequestPasswordReset>(),
      resetPassword: getIt<ResetPassword>(),
      changePassword: getIt<ChangePassword>(),
      signOut: getIt<SignOut>(),
    ),
  );
  getIt.registerSingleton<ThemeCubit>(ThemeCubit(preferences));
  getIt.registerSingleton<LocaleCubit>(LocaleCubit(preferences));
}
