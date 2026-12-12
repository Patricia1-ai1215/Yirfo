import '../ui/app_material.dart';
import '../../features/screens/presentation/screen_catalog.dart';

String appText(BuildContext context, String french, String english) =>
    Localizations.localeOf(context).languageCode == 'en' ? english : french;

String platformScreenTitle(
  BuildContext context,
  String screenId,
  String fallback,
) {
  if (Localizations.localeOf(context).languageCode != 'en') return fallback;
  return switch (screenId) {
    'sa1' => 'Platform overview',
    'sa2' => 'Clinics',
    'sa3' => 'Clinic details',
    'sa4' => 'Create a clinic',
    'sa5' => 'Activity log',
    'sa6' => 'My account',
    _ => fallback,
  };
}

String platformScreenDescription(
  BuildContext context,
  String screenId,
  String fallback,
) {
  if (Localizations.localeOf(context).languageCode != 'en') return fallback;
  return switch (screenId) {
    'sa1' => 'Monitor clinic activity and review pending requests.',
    'sa2' => 'Search and manage clinics on the platform.',
    'sa3' => 'Review clinic details and manage its status.',
    'sa4' => 'Register a clinic and its first administrator.',
    'sa5' => 'Review platform administration activity.',
    'sa6' => 'Account and sign-in details.',
    _ => fallback,
  };
}

String localizedRoleLabel(BuildContext context, ScreenRole role) {
  if (Localizations.localeOf(context).languageCode != 'en') {
    return roleLabel(role);
  }
  return switch (role) {
    ScreenRole.authentication => 'Authentication',
    ScreenRole.patient => 'Patient',
    ScreenRole.clinic => 'Clinic',
    ScreenRole.receptionist => 'Reception',
    ScreenRole.doctor => 'Doctor',
    ScreenRole.admin => 'Clinic administrator',
    ScreenRole.superAdmin => 'Platform administrator',
    ScreenRole.system => 'System',
  };
}
