import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/localization/app_text.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../bloc/auth_bloc.dart';

class AccountProfileScreen extends StatelessWidget {
  const AccountProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        if (state is! Authenticated) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                appText(
                  context,
                  'Connectez-vous pour consulter votre profil.',
                  'Sign in to view your profile.',
                ),
              ),
            ),
          );
        }

        final user = state.user;
        final colors = Theme.of(context).colorScheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: colors.primaryContainer,
                          foregroundColor: colors.onPrimaryContainer,
                          child: Text(
                            user.name.isEmpty
                                ? '?'
                                : user.name.characters.first.toUpperCase(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _roleLabel(context, user.role),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: AppSpacing.lg),
                    _ProfileValue(
                      label: appText(context, 'Adresse e-mail', 'Email'),
                      value: user.email,
                    ),
                    if (user.phone?.isNotEmpty ?? false) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _ProfileValue(
                        label: appText(context, 'Téléphone', 'Phone'),
                        value: user.phone!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () =>
                  context.read<AuthBloc>().add(const LogoutRequested()),
              icon: const Icon(Icons.logout),
              label: Text(appText(context, 'Se déconnecter', 'Sign out')),
            ),
          ],
        );
      },
    );
  }

  String _roleLabel(BuildContext context, String role) {
    final english = Localizations.localeOf(context).languageCode == 'en';
    return switch (role) {
      'PATIENT' => english ? 'Patient' : 'Patient',
      'DOCTOR' => english ? 'Doctor' : 'Médecin',
      'RECEPTIONIST' => english ? 'Receptionist' : 'Réception',
      'ADMIN' =>
        english ? 'Clinic administrator' : 'Administrateur de clinique',
      'SUPER_ADMIN' =>
        english ? 'Platform administrator' : 'Administrateur plateforme',
      _ => role,
    };
  }
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.xxs),
      SelectableText(value, style: Theme.of(context).textTheme.bodyLarge),
    ],
  );
}
