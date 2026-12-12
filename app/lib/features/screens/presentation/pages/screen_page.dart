import '../../../../core/ui/app_material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/localization/app_text.dart';
import '../../../../core/ui/brand_logo.dart';
import '../../../../features/appointments/presentation/widgets/patient_appointment_screens.dart';
import '../../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../../features/auth/presentation/pages/auth_pages.dart';
import '../../../../features/auth/presentation/pages/account_profile_screen.dart';
import '../../../../features/doctor/presentation/widgets/doctor_screens.dart';
import '../../../../features/onboarding/presentation/widgets/clinic_onboarding_screens.dart';
import '../../../../features/reception/presentation/widgets/reception_screens.dart';
import '../../../../features/admin/presentation/widgets/admin_screens.dart';
import '../../../../features/clinics/presentation/widgets/clinics_directory.dart';
import '../../../../features/clinics/presentation/widgets/clinic_join_by_code_screen.dart';
import '../../../../features/clinics/presentation/bloc/clinics_bloc.dart';
import '../../../../features/platform/presentation/widgets/platform_screens.dart';
import '../../../../features/theme/presentation/app_preferences_dialog.dart';
import '../../../../features/theme/presentation/locale_cubit.dart';
import '../../../../features/theme/presentation/theme_cubit.dart';
import '../../../../features/tickets/presentation/widgets/patient_ticket_screens.dart';
import '../screen_catalog.dart';
import 'reference_screen_page.dart';

class DesignReferencePage extends StatelessWidget {
  const DesignReferencePage({
    required this.definition,
    this.resetToken,
    this.workflowData = const {},
    super.key,
  });

  final ScreenDefinition definition;
  final String? resetToken;
  final Map<String, String> workflowData;

  @override
  Widget build(BuildContext context) => ReferenceScreenPage(
    screenId: definition.id,
    darkMode: Theme.of(context).brightness == Brightness.dark,
    resetToken: resetToken,
    clinicId: workflowData['clinicId'],
    clinicCode: workflowData['clinicCode'],
    clinicName: workflowData['clinicName'],
    appointmentId: workflowData['appointmentId'],
    userId: workflowData['userId'],
    doctorId: workflowData['doctorId'],
    itemId: workflowData['itemId'],
    itemType: workflowData['itemType'],
    date: workflowData['date'],
    startTime: workflowData['startTime'],
  );
}

class NativeScreenPage extends StatefulWidget {
  const NativeScreenPage({required this.definition, super.key});

  final ScreenDefinition definition;

  @override
  State<NativeScreenPage> createState() => _NativeScreenPageState();
}

class _NativeScreenPageState extends State<NativeScreenPage> {
  bool _requestedClinics = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedClinics && widget.definition.id == 'p2') {
      _requestedClinics = true;
      context.read<ClinicsBloc>().add(const ClinicsRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final definition = widget.definition;
    final authenticationPage = switch (definition.id) {
      '1' => const SplashPage(),
      '2' => const LoginPage(),
      '3' => const RegisterPage(),
      '4' => const ForgotPasswordPage(),
      '5' => ResetPasswordPage(
        token: GoRouterState.of(context).uri.queryParameters['token'] ?? '',
      ),
      '6' => const ChangePasswordPage(),
      '7' => const SessionExpiredPage(),
      _ => null,
    };
    if (authenticationPage != null) return authenticationPage;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const BrandLogo(size: 32),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                platformScreenTitle(context, definition.id, definition.title),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: appText(context, 'Préférences', 'Preferences'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AppPreferencesDialog(),
            ),
            icon: const Icon(Icons.tune),
          ),
          PopupMenuButton<String>(
            tooltip: appText(context, 'Compte', 'Account'),
            onSelected: (value) => _handleMenuAction(context, value),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'logout',
                child: Text(appText(context, 'Se déconnecter', 'Sign out')),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                AppSpacing.md,
                AppSpacing.pageHorizontal,
                AppSpacing.xl,
              ),
              children: [
                _PageHeading(definition: definition),
                const SizedBox(height: AppSpacing.md),
                _ScreenContent(definition: definition),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _BottomNavigation(definition: definition),
    );
  }

  void _handleMenuAction(BuildContext context, String action) {
    switch (action) {
      case 'logout':
        context.read<AuthBloc>().add(const LogoutRequested());
    }
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizedRoleLabel(context, definition.role).toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: colors.primary,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          platformScreenTitle(context, definition.id, definition.title),
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          platformScreenDescription(
            context,
            definition.id,
            definition.description,
          ),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ScreenContent extends StatelessWidget {
  const _ScreenContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    if (const {'d6', 'p15', 'sa6'}.contains(definition.id)) {
      return const AccountProfileScreen();
    }
    if (const {'r1', 'r2', 'r3', 'r4', 'r5', 'r6'}.contains(definition.id)) {
      return ReceptionScreens(screenId: definition.id);
    }
    if (const {
      'a1',
      'a2',
      'a3',
      'a4',
      'a5',
      'a6',
      'a7',
      'a8',
    }.contains(definition.id)) {
      return AdminScreens(screenId: definition.id);
    }
    if (const {'d1', 'd2', 'd3', 'd4', 'd5'}.contains(definition.id)) {
      return DoctorScreens(screenId: definition.id);
    }
    if (const {
      'sa1',
      'sa2',
      'sa3',
      'sa4',
      'sa5',
      'sa6',
    }.contains(definition.id)) {
      return PlatformScreens(screenId: definition.id);
    }
    if (definition.id == 'm4') {
      return const ClinicJoinByCodeScreen();
    }
    if (const {'m1', 'm2', 'm3'}.contains(definition.id)) {
      return ClinicOnboardingScreens(screenId: definition.id);
    }
    if (const {'p8', 'p9', 'p10', 'p11', 'p12'}.contains(definition.id)) {
      return PatientTicketScreens(screenId: definition.id);
    }
    if (const {
      'p1',
      'p3',
      'p4',
      'p5',
      'p6',
      'p7',
      'p13',
      'p14',
    }.contains(definition.id)) {
      return PatientAppointmentScreens(screenId: definition.id);
    }
    return switch (definition.layout) {
      ScreenLayout.overview => _OverviewContent(definition: definition),
      ScreenLayout.list => _ListContent(definition: definition),
      ScreenLayout.detail => _DetailContent(definition: definition),
      ScreenLayout.form => _FormContent(definition: definition),
      ScreenLayout.queue => _QueueContent(definition: definition),
      ScreenLayout.history => const _HistoryContent(),
      ScreenLayout.profile => const _ProfileContent(),
      ScreenLayout.settings => const _SettingsContent(),
      ScreenLayout.status => _StatusContent(definition: definition),
      ScreenLayout.television => const _TelevisionContent(),
    };
  }
}

class _OverviewContent extends StatelessWidget {
  const _OverviewContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final metrics = switch (definition.role) {
      ScreenRole.patient => const [
        _Metric('Prochain rendez-vous', 'Aucun', Icons.event_available),
        _Metric('Tickets actifs', '0', Icons.confirmation_number_outlined),
        _Metric('Visites', '3', Icons.history),
      ],
      ScreenRole.superAdmin => const [
        _Metric('Cliniques', '12', Icons.local_hospital_outlined),
        _Metric('En attente', '2', Icons.hourglass_top),
        _Metric('Actives', '10', Icons.check_circle_outline),
      ],
      _ => const [
        _Metric('En attente', '08', Icons.hourglass_top),
        _Metric('Aujourd’hui', '24', Icons.event_available),
        _Metric('Terminées', '16', Icons.task_alt),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (definition.role == ScreenRole.patient)
          _EmptyAppointmentCard(
            action: definition.action ?? 'Prendre un rendez-vous',
            onPressed: () => _runAction(
              context,
              definition.id,
              definition.action ?? 'Prendre un rendez-vous',
            ),
          ),
        if (definition.id == 'p1')
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/m4'),
            icon: const Icon(Icons.vpn_key_outlined),
            label: const Text('Rejoindre par code ou invitation'),
          ),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final metric in metrics)
              SizedBox(width: 210, child: _MetricCard(metric: metric)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const _SectionTitle(title: 'Activité récente'),
        const SizedBox(height: AppSpacing.xs),
        const _ActivityTile(
          icon: Icons.calendar_month,
          title: 'Aucun rendez-vous récent',
          subtitle: 'Vos prochaines étapes apparaîtront ici.',
        ),
        const _ActivityTile(
          icon: Icons.notifications_none,
          title: 'Tout est à jour',
          subtitle: 'Vous ne manquez aucune information.',
        ),
      ],
    );
  }
}

class _ListContent extends StatelessWidget {
  const _ListContent({required this.definition});
  final ScreenDefinition definition;

  List<_ListItem> get items => switch (definition.id) {
    'p2' || 'a5' || 'sa2' => const [
      _ListItem(
        'Clinique Wend-Panga',
        'Ouverte · Ouagadougou',
        Icons.local_hospital,
      ),
      _ListItem(
        'Centre médical Yennenga',
        'Ouvert · Zone du Bois',
        Icons.local_hospital,
      ),
      _ListItem(
        'Clinique Saint Camille',
        'Ouvre demain à 08:00',
        Icons.local_hospital,
      ),
    ],
    'p4' => const [
      _ListItem(
        'Aujourd’hui, 10:30',
        'Disponible · Dr. Awa Kaboré',
        Icons.schedule,
      ),
      _ListItem(
        'Aujourd’hui, 11:00',
        'Disponible · Dr. Awa Kaboré',
        Icons.schedule,
      ),
      _ListItem('Demain, 09:00', 'Disponible · Dr. Awa Kaboré', Icons.schedule),
    ],
    'd1' || 'd4' => const [
      _ListItem(
        '08:30 · Aïcha O.',
        'Rendez-vous · En attente',
        Icons.person_outline,
      ),
      _ListItem('09:00 · Issa T.', 'File · En attente', Icons.person_outline),
      _ListItem(
        '09:30 · Mariam S.',
        'Rendez-vous · Appelé',
        Icons.person_outline,
      ),
    ],
    'a2' || 'a6' => const [
      _ListItem(
        'Awa Kaboré',
        'Médecin · Clinique Wend-Panga',
        Icons.person_outline,
      ),
      _ListItem(
        'Issa Sawadogo',
        'Réception · Clinique Wend-Panga',
        Icons.person_outline,
      ),
      _ListItem(
        'Mariam Ouédraogo',
        'Médecin · Centre Yennenga',
        Icons.person_outline,
      ),
    ],
    'r3' => const [
      _ListItem(
        'Aïcha Ouedraogo',
        '09:00 · À confirmer',
        Icons.qr_code_scanner,
      ),
      _ListItem('Issa Traoré', '09:30 · À confirmer', Icons.event_available),
      _ListItem(
        'Mariam Sawadogo',
        '10:00 · Arrivée confirmée',
        Icons.check_circle_outline,
      ),
    ],
    _ => const [
      _ListItem(
        'Consultation générale',
        'Aujourd’hui · 09:00',
        Icons.event_note,
      ),
      _ListItem(
        'Clinique Wend-Panga',
        'Ouagadougou · Ouverte',
        Icons.local_hospital,
      ),
      _ListItem(
        'Mise à jour récente',
        'Il y a quelques minutes',
        Icons.notifications_none,
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    if (definition.id == 'p2') {
      final destination =
          GoRouterState.of(context).uri.queryParameters['destination'] == 'p8'
          ? 'p8'
          : 'p3';
      return ClinicsDirectory(destination: destination);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: definition.role == ScreenRole.doctor
                ? 'Rechercher un patient'
                : 'Rechercher',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Filtres',
              onPressed: () => _showMessage(context, 'Filtres'),
              icon: const Icon(Icons.tune),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            for (final label in const ['Tous', 'À venir', 'Terminés'])
              FilterChip(
                label: Text(label),
                selected: label == 'Tous',
                onSelected: (_) {},
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final item in items)
          Card(
            child: ListTile(
              minVerticalPadding: AppSpacing.xs,
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                foregroundColor: Theme.of(
                  context,
                ).colorScheme.onPrimaryContainer,
                child: Icon(item.icon),
              ),
              title: Text(item.title),
              subtitle: Text(item.subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openListItem(context, definition.id, item.title),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        TextButton.icon(
          onPressed: () => _showMessage(context, 'Chargement de la suite'),
          icon: const Icon(Icons.expand_more),
          label: const Text('Voir tout'),
        ),
        if (definition.action != null) ...[
          const SizedBox(height: AppSpacing.xs),
          FilledButton.icon(
            onPressed: () =>
                _runAction(context, definition.id, definition.action!),
            icon: const Icon(Icons.add),
            label: Text(definition.action!),
          ),
        ],
      ],
    );
  }
}

class _DetailContent extends StatelessWidget {
  const _DetailContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      child: Icon(
                        definition.role == ScreenRole.patient
                            ? Icons.local_hospital
                            : Icons.person_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _detailTitle(definition.id),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          const _StatusBadge(
                            label: 'Confirmé',
                            icon: Icons.check_circle_outline,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const _DetailRow(
                  icon: Icons.schedule,
                  label: 'Date et heure',
                  value: 'Aujourd’hui, 10:30',
                ),
                const _DetailRow(
                  icon: Icons.location_on_outlined,
                  label: 'Lieu',
                  value: 'Clinique Wend-Panga',
                ),
                const _DetailRow(
                  icon: Icons.person_outline,
                  label: 'Médecin',
                  value: 'Dr. Awa Kaboré',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Informations complémentaires'),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Adresse'),
              subtitle: Text('Ouagadougou, Burkina Faso'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('À apporter'),
              subtitle: Text('Présentez votre confirmation à l’accueil.'),
            ),
          ],
        ),
        if (definition.action != null) ...[
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () =>
                _runAction(context, definition.id, definition.action!),
            child: Text(definition.action!),
          ),
        ],
      ],
    );
  }
}

class _FormContent extends StatelessWidget {
  const _FormContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final fields = switch (definition.id) {
      'a3' => const ['Nom complet', 'Adresse e-mail', 'Rôle', 'Clinique'],
      'r2' => const ['Nom du patient', 'Téléphone (facultatif)'],
      'm1' || 'sa4' => const [
        'Nom de la clinique',
        'Adresse',
        'Téléphone',
        'Adresse e-mail',
      ],
      'm4' => const ['Code de la clinique'],
      '3' => const [
        'Nom complet',
        'Adresse e-mail',
        'Mot de passe',
        'Confirmer le mot de passe',
      ],
      '4' => const ['Adresse e-mail'],
      '5' => const ['Code de réinitialisation', 'Nouveau mot de passe'],
      '6' => const ['Mot de passe temporaire', 'Nouveau mot de passe'],
      _ => const ['Nom', 'Adresse e-mail', 'Mot de passe'],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              children: [
                for (var i = 0; i < fields.length; i++) ...[
                  TextField(
                    obscureText: fields[i].toLowerCase().contains(
                      'mot de passe',
                    ),
                    decoration: InputDecoration(
                      labelText: fields[i],
                      prefixIcon: Icon(_fieldIcon(fields[i])),
                    ),
                  ),
                  if (i < fields.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (definition.action != null)
          FilledButton(
            onPressed: () => _showMessage(
              context,
              'Vérifiez les informations puis réessayez.',
            ),
            child: Text(definition.action!),
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Les données sont validées avant envoi. Les erreurs s’affichent sous le champ concerné.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _QueueContent extends StatelessWidget {
  const _QueueContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final isPatient = definition.role == ScreenRole.patient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                Text(
                  isPatient ? 'Votre position' : 'Patient en cours',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isPatient ? '04' : 'Aïcha O.',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  isPatient ? 'En attente · environ 20 min' : 'Ticket Q-024',
                ),
                const SizedBox(height: AppSpacing.sm),
                LinearProgressIndicator(
                  value: isPatient ? 0.58 : null,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (definition.action != null)
          FilledButton.icon(
            onPressed: () =>
                _runAction(context, definition.id, definition.action!),
            icon: Icon(
              isPatient ? Icons.cancel_outlined : Icons.campaign_outlined,
            ),
            label: Text(definition.action!),
          ),
        const SizedBox(height: AppSpacing.md),
        _SectionTitle(title: isPatient ? 'Dans la file' : 'Prochains patients'),
        const _ActivityTile(
          icon: Icons.confirmation_number_outlined,
          title: 'Ticket Q-025',
          subtitle: 'En attente · rendez-vous 10:45',
        ),
        const _ActivityTile(
          icon: Icons.confirmation_number_outlined,
          title: 'Ticket Q-026',
          subtitle: 'En attente · rendez-vous 11:00',
        ),
      ],
    );
  }
}

class _HistoryContent extends StatelessWidget {
  const _HistoryContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                metric: _Metric('Visites', '12', Icons.health_and_safety),
              ),
            ),
            SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _MetricCard(
                metric: _Metric('Absences', '1', Icons.event_busy),
              ),
            ),
          ],
        ),
        SizedBox(height: AppSpacing.md),
        _SectionTitle(title: 'Novembre 2026'),
        _ActivityTile(
          icon: Icons.check_circle_outline,
          title: 'Consultation terminée',
          subtitle: 'Clinique Wend-Panga · 12 novembre',
        ),
        _ActivityTile(
          icon: Icons.event_busy,
          title: 'Rendez-vous manqué',
          subtitle: 'Centre médical Yennenga · 03 novembre',
        ),
      ],
    );
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent();

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is Authenticated ? authState.user : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person,
                    color: Theme.of(context).colorScheme.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Mon profil',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(user?.email ?? 'Compte YirfoHqueue'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const _ThemeChooser(),
        const SizedBox(height: AppSpacing.xs),
        const _LanguageChooser(),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () =>
              context.read<AuthBloc>().add(const LogoutRequested()),
          icon: const Icon(Icons.logout),
          label: Text(appText(context, 'Se déconnecter', 'Sign out')),
        ),
      ],
    );
  }
}

class _SettingsContent extends StatelessWidget {
  const _SettingsContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _ThemeChooser(),
        SizedBox(height: AppSpacing.xs),
        _LanguageChooser(),
      ],
    );
  }
}

class _StatusContent extends StatelessWidget {
  const _StatusContent({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final icon = switch (definition.id) {
      's1' => Icons.wifi_off,
      's2' => Icons.cloud_off_outlined,
      's3' => Icons.lock_outline,
      's4' => Icons.construction_outlined,
      's5' => Icons.inbox_outlined,
      '7' => Icons.lock_clock_outlined,
      'p10' => Icons.campaign_outlined,
      'p11' => Icons.check_circle_outline,
      'm2' => Icons.mark_email_read_outlined,
      _ => Icons.event_available,
    };
    final statusTitle = switch (definition.id) {
      'p8' => 'Prêt pour votre arrivée ?',
      'p10' => 'C’est à vous !',
      'p11' => 'Votre visite est terminée',
      's1' => 'Vous êtes hors ligne',
      's2' => 'Service momentanément indisponible',
      's3' => 'Accès refusé',
      's4' => 'Yirfo est en maintenance',
      's5' => 'Rien à afficher pour le moment',
      _ => definition.title,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                icon,
                size: 30,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              statusTitle,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              definition.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (definition.action != null) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () =>
                    _runAction(context, definition.id, definition.action!),
                child: Text(definition.action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TelevisionContent extends StatelessWidget {
  const _TelevisionContent();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Text(
              'NUMÉROS APPELÉS',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(letterSpacing: 1.2),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Q-023',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.onPrimaryContainer,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text('Veuillez vous présenter au guichet.'),
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const _ActivityTile(
              icon: Icons.campaign_outlined,
              title: 'Q-022',
              subtitle: 'Guichet 1',
            ),
            const _ActivityTile(
              icon: Icons.campaign_outlined,
              title: 'Q-021',
              subtitle: 'Guichet 2',
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({required this.definition});
  final ScreenDefinition definition;

  @override
  Widget build(BuildContext context) {
    final links = switch (definition.role) {
      ScreenRole.patient => const [
        ('Accueil', 'p1', Icons.home_outlined),
        ('Cliniques', 'p2', Icons.local_hospital_outlined),
        ('Rendez-vous', 'p6', Icons.calendar_month_outlined),
        ('Historique', 'p13', Icons.history),
        ('Profil', 'p15', Icons.person_outline),
      ],
      ScreenRole.doctor => const [
        ('Patients', 'd1', Icons.people_outline),
        ('Historique', 'd5', Icons.history),
        ('Profil', 'd6', Icons.person_outline),
      ],
      ScreenRole.receptionist => const [
        ('File', 'r1', Icons.groups_outlined),
        ('Guichet', 'r2', Icons.confirmation_number_outlined),
        ('Arrivées', 'r3', Icons.qr_code_scanner),
        ('Paramètres', 'r6', Icons.settings_outlined),
      ],
      ScreenRole.admin => const [
        ('Accueil', 'a1', Icons.dashboard_outlined),
        ('Personnel', 'a2', Icons.people_outline),
        ('Clinique', 'a5', Icons.local_hospital_outlined),
        ('Journal', 'a7', Icons.history),
      ],
      ScreenRole.superAdmin => const [
        ('Accueil', 'sa1', Icons.dashboard_outlined),
        ('Cliniques', 'sa2', Icons.local_hospital_outlined),
        ('Journal', 'sa5', Icons.history),
        ('Profil', 'sa6', Icons.person_outline),
      ],
      _ => const <(String, String, IconData)>[],
    };
    if (links.isEmpty) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: Row(
          children: [
            for (final link in links)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: definition.id == link.$2,
                  label: link.$1,
                  child: InkWell(
                    onTap: () => context.go('/screens/${link.$2}'),
                    child: SizedBox(
                      height: 64,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            link.$3,
                            size: 22,
                            color: definition.id == link.$2
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            link.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Metric {
  const _Metric(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});
  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(metric.icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: AppSpacing.xs),
            Text(
              metric.value,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              metric.label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAppointmentCard extends StatelessWidget {
  const _EmptyAppointmentCard({required this.action, required this.onPressed});
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Icon(
              Icons.event_available,
              size: 36,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Aucune consultation prévue',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Réservez un rendez-vous avec un médecin ou prenez un ticket le jour même.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.calendar_month),
              label: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.xxs,
        bottom: AppSpacing.xxs,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _ListItem {
  const _ListItem(this.title, this.subtitle, this.icon);
  final String title;
  final String subtitle;
  final IconData icon;
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(label)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14),
            const SizedBox(width: AppSpacing.xxs),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _ThemeChooser extends StatelessWidget {
  const _ThemeChooser();

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeCubit>().state;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: DropdownButtonFormField<ThemeMode>(
          initialValue: themeMode,
          decoration: InputDecoration(
            labelText: appText(context, 'Apparence', 'Appearance'),
            prefixIcon: const Icon(Icons.brightness_6_outlined),
            border: InputBorder.none,
          ),
          items: [
            DropdownMenuItem(
              value: ThemeMode.system,
              child: Text(appText(context, 'Selon le système', 'System')),
            ),
            DropdownMenuItem(
              value: ThemeMode.light,
              child: Text(appText(context, 'Clair', 'Light')),
            ),
            DropdownMenuItem(
              value: ThemeMode.dark,
              child: Text(appText(context, 'Sombre', 'Dark')),
            ),
          ],
          onChanged: (mode) {
            if (mode != null) context.read<ThemeCubit>().setThemeMode(mode);
          },
        ),
      ),
    );
  }
}

class _LanguageChooser extends StatelessWidget {
  const _LanguageChooser();

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<LocaleCubit>().state.languageCode;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: DropdownButtonFormField<String>(
          initialValue: languageCode,
          decoration: InputDecoration(
            labelText: appText(context, 'Langue', 'Language'),
            prefixIcon: const Icon(Icons.language),
            border: InputBorder.none,
          ),
          items: const [
            DropdownMenuItem(value: 'fr', child: Text('Français')),
            DropdownMenuItem(value: 'en', child: Text('English')),
          ],
          onChanged: (language) {
            if (language != null) {
              context.read<LocaleCubit>().setLanguage(language);
            }
          },
        ),
      ),
    );
  }
}

String _detailTitle(String id) => switch (id) {
  'p3' || 'a5' || 'sa3' => 'Clinique Wend-Panga',
  'p5' || 'p7' => 'Rendez-vous confirmé',
  'a4' => 'Compte du personnel',
  'd2' => 'Aïcha Ouedraogo',
  _ => 'Informations détaillées',
};

IconData _fieldIcon(String label) {
  final value = label.toLowerCase();
  if (value.contains('e-mail')) return Icons.mail_outline;
  if (value.contains('mot de passe')) return Icons.lock_outline;
  if (value.contains('téléphone')) return Icons.phone_outlined;
  if (value.contains('adresse')) return Icons.location_on_outlined;
  if (value.contains('code')) return Icons.pin_outlined;
  if (value.contains('rôle')) return Icons.badge_outlined;
  return Icons.edit_outlined;
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void _openListItem(BuildContext context, String screenId, String title) {
  final nextScreen = switch (screenId) {
    'p4' => 'p5',
    'p6' => 'p7',
    'd1' || 'd4' => 'd2',
    'a2' => 'a4',
    'a6' => 'a3',
    'r3' => 'r1',
    'sa2' => 'sa3',
    _ => null,
  };
  if (nextScreen == null) {
    _showMessage(context, title);
  } else {
    context.go('/screens/$nextScreen');
  }
}

void _runAction(BuildContext context, String screenId, String label) {
  final nextScreen = switch (screenId) {
    'p1' => 'p2',
    'p3' => 'p4',
    'p4' => 'p5',
    'p5' => 'p6',
    'p7' => 'p8',
    'p8' => 'p9',
    'p9' => 'p12',
    'p11' || 'p12' => 'p13',
    'a2' => 'a3',
    'a3' => 'a2',
    'm1' => 'm2',
    'm4' => 'm3',
    'r2' => 'r1',
    'sa2' => 'sa4',
    'sa4' => 'sa2',
    'd2' => 'd1',
    _ => null,
  };
  if (nextScreen == null) {
    _showMessage(context, label);
  } else {
    context.go('/screens/$nextScreen');
  }
}
