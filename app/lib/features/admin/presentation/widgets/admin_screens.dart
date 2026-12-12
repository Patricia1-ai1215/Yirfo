import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../domain/entities/admin_entities.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/admin_bloc.dart';

class AdminScreens extends StatefulWidget {
  const AdminScreens({required this.screenId, super.key});
  final String screenId;

  @override
  State<AdminScreens> createState() => _AdminScreensState();
}

class _AdminScreensState extends State<AdminScreens> {
  String? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.screenId == _lastRequest) return;
    _lastRequest = widget.screenId;
    final bloc = context.read<AdminBloc>();
    if (widget.screenId == 'a1') {
      bloc.add(const AdminOverviewRequested());
    } else if (widget.screenId == 'a2') {
      bloc.add(const AdminStaffRequested());
    } else if (widget.screenId == 'a5') {
      bloc.add(const AdminClinicRequested());
    } else if (widget.screenId == 'a6') {
      final authState = context.read<AuthBloc>().state;
      final clinicId = authState is Authenticated
          ? authState.user.clinicId ?? ''
          : '';
      if (clinicId.isNotEmpty) {
        bloc.add(AdminDoctorsRequested(clinicId));
      }
    } else if (widget.screenId == 'a7') {
      bloc.add(const AdminAuditRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    return switch (widget.screenId) {
      'a1' => const _AdminOverviewScreen(),
      'a2' => const _AdminStaffScreen(),
      'a3' =>
        uri.queryParameters['mode'] == 'invite'
            ? const _AdminCreateStaffInvitationScreen()
            : const _AdminCreateStaffScreen(),
      'a4' => _AdminDeactivateScreen(
        userId: uri.queryParameters['id'] ?? '',
        name: uri.queryParameters['name'] ?? 'Ce compte',
        role: uri.queryParameters['role'] ?? '',
        isActive: uri.queryParameters['active'] == 'true',
        isOwner: uri.queryParameters['owner'] == 'true',
      ),
      'a5' => const _AdminClinicScreen(),
      'a6' => const _AdminDoctorsScreen(),
      'a7' => const _AdminAuditScreen(),
      'a8' => const _AdminSettingsScreen(),
      _ => const SizedBox.shrink(),
    };
  }
}

class _AdminOverviewScreen extends StatelessWidget {
  const _AdminOverviewScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<AdminBloc, AdminState>(
    builder: (context, state) {
      final overview = state.overview;
      if (overview == null &&
          state.overviewStatus == AdminRequestStatus.loading) {
        return const _AdminLoading();
      }
      if (overview == null &&
          state.overviewStatus == AdminRequestStatus.failure) {
        return _AdminMessage(
          title: 'Vue d’ensemble indisponible',
          message:
              state.overviewError ?? 'Impossible de charger les indicateurs.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<AdminBloc>().add(const AdminOverviewRequested()),
        );
      }
      if (overview == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.overviewStatus == AdminRequestStatus.loading)
            const LinearProgressIndicator(),
          Row(
            children: [
              Expanded(
                child: _AdminMetric(
                  value: '${overview.doctors}',
                  label: 'Médecins',
                  icon: Icons.medical_services_outlined,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _AdminMetric(
                  value: '${overview.staff}',
                  label: 'Personnel',
                  icon: Icons.people_outline,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _AdminMetric(
                  value: '${overview.patientsToday}',
                  label: 'Patients aujourd’hui',
                  icon: Icons.groups_outlined,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _AdminMetric(
                  value: overview.queuePaused ? 'En pause' : 'Active',
                  label: 'File de la clinique',
                  icon: overview.queuePaused
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _AdminInfoCard(
            title: 'Statut de la clinique',
            subtitle: _clinicStatus(overview.clinicStatus),
            icon: Icons.local_hospital_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: () => context.go('/screens/a2'),
            icon: const Icon(Icons.people_outline),
            label: const Text('Gérer le personnel'),
          ),
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/a3'),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Créer un compte de personnel'),
          ),
        ],
      );
    },
  );
}

class _AdminStaffScreen extends StatelessWidget {
  const _AdminStaffScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<AdminBloc, AdminState>(
    builder: (context, state) {
      if (state.staff.isEmpty &&
          state.staffStatus == AdminRequestStatus.loading) {
        return const _AdminLoading();
      }
      if (state.staff.isEmpty &&
          state.staffStatus == AdminRequestStatus.failure) {
        return _AdminMessage(
          title: 'Personnel indisponible',
          message: state.staffError ?? 'Impossible de charger les comptes.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<AdminBloc>().add(const AdminStaffRequested()),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.staffStatus == AdminRequestStatus.loading)
            const LinearProgressIndicator(),
          if (state.staff.isEmpty)
            const _AdminMessage(
              title: 'Aucun compte de personnel',
              message: 'Créez un compte pour un médecin ou un réceptionniste.',
            )
          else
            for (final member in state.staff)
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Icon(_roleIcon(member.role))),
                  title: Text(member.name),
                  subtitle: Text(
                    '${_roleLabel(member.role)} · ${member.email}'
                    '${member.isOwner ? ' · Propriétaire' : ''}'
                    '${member.isActive ? '' : ' · Désactivé'}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(
                    Uri(
                      path: '/screens/a4',
                      queryParameters: {
                        'id': member.id,
                        'name': member.name,
                        'role': member.role,
                        'active': '${member.isActive}',
                        'owner': '${member.isOwner}',
                      },
                    ).toString(),
                  ),
                ),
              ),
          const SizedBox(height: AppSpacing.xs),
          FilledButton.icon(
            onPressed: () => context.go('/screens/a3'),
            icon: const Icon(Icons.add),
            label: const Text('Créer un compte'),
          ),
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/a3?mode=invite'),
            icon: const Icon(Icons.mark_email_read_outlined),
            label: const Text('Inviter un médecin ou réceptionniste'),
          ),
        ],
      );
    },
  );
}

class _AdminCreateStaffScreen extends StatefulWidget {
  const _AdminCreateStaffScreen();

  @override
  State<_AdminCreateStaffScreen> createState() =>
      _AdminCreateStaffScreenState();
}

class _AdminCreateStaffScreenState extends State<_AdminCreateStaffScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _specialityController = TextEditingController();
  String _role = 'RECEPTIONIST';

  bool get _canCreateAdmin {
    final authState = context.read<AuthBloc>().state;
    return authState is Authenticated && authState.user.isOwner;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _specialityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<AdminBloc, AdminState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == AdminRequestStatus.success &&
        current.lastAction == 'create' &&
        current.createdAccount != null,
    listener: (context, state) => _showTemporaryPassword(
      context,
      state.createdAccount!.temporaryPassword,
    ),
    builder: (context, state) => Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _AdminInfoCard(
            title: 'Nouveau compte',
            subtitle:
                'Le mot de passe temporaire sera affiché une seule fois. Le nouveau membre devra le modifier à sa première connexion.',
            icon: Icons.person_add_alt_1_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nom complet',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) => (value?.trim().length ?? 0) < 2
                ? 'Saisissez un nom valide.'
                : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Adresse e-mail',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                  ? null
                  : 'Saisissez une adresse e-mail valide.';
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Téléphone (facultatif)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: const InputDecoration(
              labelText: 'Fonction',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            items: [
              const DropdownMenuItem(
                value: 'RECEPTIONIST',
                child: Text('Réceptionniste'),
              ),
              const DropdownMenuItem(value: 'DOCTOR', child: Text('Médecin')),
              if (_canCreateAdmin)
                const DropdownMenuItem(
                  value: 'ADMIN',
                  child: Text('Administrateur'),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _role = value);
            },
          ),
          if (_role == 'DOCTOR') ...[
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _specialityController,
              decoration: const InputDecoration(
                labelText: 'Spécialité',
                prefixIcon: Icon(Icons.medical_services_outlined),
              ),
              validator: (value) =>
                  _role == 'DOCTOR' && (value?.trim().length ?? 0) < 2
                  ? 'Saisissez la spécialité du médecin.'
                  : null,
            ),
          ],
          if (state.actionError != null)
            _AdminInlineError(message: state.actionError!),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: state.actionStatus == AdminRequestStatus.loading
                ? null
                : _submit,
            icon: state.actionStatus == AdminRequestStatus.loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: const Text('Créer le compte'),
          ),
          TextButton.icon(
            onPressed: () => context.go('/screens/a3?mode=invite'),
            icon: const Icon(Icons.mark_email_read_outlined),
            label: const Text('Créer plutôt une invitation'),
          ),
          TextButton(
            onPressed: () => context.go('/screens/a2'),
            child: const Text('Annuler'),
          ),
        ],
      ),
    ),
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AdminBloc>().add(
      AdminStaffCreationRequested(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        role: _role,
        phone: _phoneController.text.trim(),
        speciality: _role == 'DOCTOR'
            ? _specialityController.text.trim()
            : null,
      ),
    );
  }

  Future<void> _showTemporaryPassword(
    BuildContext context,
    String password,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Compte créé'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Transmettez ce mot de passe au membre du personnel. '
              'Il ne sera plus affiché après fermeture.',
            ),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(
              password,
              style: Theme.of(
                dialogContext,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('J’ai noté le mot de passe'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    context.read<AdminBloc>().add(const AdminTemporaryPasswordDismissed());
    context.go('/screens/a2');
  }
}

class _AdminCreateStaffInvitationScreen extends StatefulWidget {
  const _AdminCreateStaffInvitationScreen();

  @override
  State<_AdminCreateStaffInvitationScreen> createState() =>
      _AdminCreateStaffInvitationScreenState();
}

class _AdminCreateStaffInvitationScreenState
    extends State<_AdminCreateStaffInvitationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _specialityController = TextEditingController();
  String _role = 'RECEPTIONIST';

  @override
  void dispose() {
    _emailController.dispose();
    _specialityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<AdminBloc, AdminState>(
    listenWhen: (previous, current) =>
        previous.createdInvitation != current.createdInvitation &&
        current.createdInvitation != null,
    listener: (context, state) =>
        _showInvitation(context, state.createdInvitation!),
    builder: (context, state) {
      final creating =
          state.lastAction == 'inviteStaff' &&
          state.actionStatus == AdminRequestStatus.loading;
      return Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _AdminInfoCard(
              title: 'Inviter un membre du personnel',
              subtitle:
                  'Le membre doit créer ou utiliser un compte patient avec cette adresse, puis saisir le code dans « Rejoindre par code ». Le code est à usage unique et valable 7 jours.',
              icon: Icons.mark_email_read_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Adresse e-mail du membre',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                    ? null
                    : 'Saisissez une adresse e-mail valide.';
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(
                labelText: 'Fonction',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'RECEPTIONIST',
                  child: Text('Réceptionniste'),
                ),
                DropdownMenuItem(value: 'DOCTOR', child: Text('Médecin')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _role = value);
              },
            ),
            if (_role == 'DOCTOR') ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _specialityController,
                decoration: const InputDecoration(
                  labelText: 'Spécialité',
                  prefixIcon: Icon(Icons.medical_services_outlined),
                ),
                validator: (value) =>
                    _role == 'DOCTOR' && (value?.trim().length ?? 0) < 2
                    ? 'Saisissez la spécialité du médecin.'
                    : null,
              ),
            ],
            if (state.lastAction == 'inviteStaff' &&
                state.actionStatus == AdminRequestStatus.failure &&
                state.actionError != null)
              _AdminInlineError(message: state.actionError!),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: creating ? null : _submit,
              icon: creating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.vpn_key_outlined),
              label: const Text('Créer le code d’invitation'),
            ),
            TextButton(
              onPressed: () => context.go('/screens/a3'),
              child: const Text('Créer directement un compte à la place'),
            ),
            TextButton(
              onPressed: () => context.go('/screens/a2'),
              child: const Text('Annuler'),
            ),
          ],
        ),
      );
    },
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AdminBloc>().add(
      AdminStaffInvitationCreationRequested(
        email: _emailController.text.trim(),
        role: _role,
        speciality: _role == 'DOCTOR'
            ? _specialityController.text.trim()
            : null,
      ),
    );
  }

  Future<void> _showInvitation(
    BuildContext context,
    AdminStaffInvitation invitation,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Code d’invitation créé'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pour ${invitation.email} · '
                '${invitation.role == 'DOCTOR' ? 'Médecin' : 'Réceptionniste'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: QrImageView(
                  data: invitation.token,
                  size: 200,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SelectableText(
                invitation.token,
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Expire le ${invitation.expiresAt.toLocal()}.\n'
                'Partagez-le uniquement avec la personne invitée. '
                'Ce code ne sera plus affiché après fermeture.',
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: invitation.token)),
            icon: const Icon(Icons.copy),
            label: const Text('Copier'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Terminé'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    context.read<AdminBloc>().add(const AdminStaffInvitationDismissed());
    context.go('/screens/a2');
  }
}

class _AdminDeactivateScreen extends StatelessWidget {
  const _AdminDeactivateScreen({
    required this.userId,
    required this.name,
    required this.role,
    required this.isActive,
    required this.isOwner,
  });

  final String userId;
  final String name;
  final String role;
  final bool isActive;
  final bool isOwner;

  @override
  Widget build(BuildContext context) => BlocConsumer<AdminBloc, AdminState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == AdminRequestStatus.success &&
        current.lastAction == 'staffStatus',
    listener: (context, state) => context.go('/screens/a2'),
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AdminInfoCard(
          title: name,
          subtitle: '${_roleLabel(role)} · ${isActive ? 'Actif' : 'Désactivé'}',
          icon: _roleIcon(role),
        ),
        const SizedBox(height: AppSpacing.sm),
        _AdminMessage(
          title: isOwner ? 'Compte propriétaire protégé' : 'Accès au compte',
          message: isOwner
              ? 'Le compte propriétaire ne peut pas être désactivé par un autre administrateur.'
              : isActive
              ? 'La désactivation révoque immédiatement les sessions actives de ce compte.'
              : 'Ce compte est déjà désactivé.',
        ),
        if (state.actionError != null)
          _AdminInlineError(message: state.actionError!),
        const SizedBox(height: AppSpacing.md),
        if ((isActive && !isOwner) || !isActive)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: isActive
                  ? Theme.of(context).colorScheme.error
                  : null,
              foregroundColor: isActive
                  ? Theme.of(context).colorScheme.onError
                  : null,
            ),
            onPressed:
                state.actionStatus == AdminRequestStatus.loading ||
                    userId.isEmpty
                ? null
                : () => _confirm(context, nextActive: !isActive),
            icon: Icon(
              isActive
                  ? Icons.person_off_outlined
                  : Icons.person_add_alt_1_outlined,
            ),
            label: Text(
              isActive ? 'Désactiver ce compte' : 'Réactiver ce compte',
            ),
          ),
        TextButton(
          onPressed: () => context.go('/screens/a2'),
          child: const Text('Retour au personnel'),
        ),
      ],
    ),
  );

  Future<void> _confirm(
    BuildContext context, {
    required bool nextActive,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          nextActive ? 'Réactiver le compte ?' : 'Désactiver le compte ?',
        ),
        content: Text(
          nextActive
              ? 'Le compte de $name pourra à nouveau accéder à la clinique.'
              : 'Les sessions de $name seront révoquées immédiatement. '
                    'Cette action affecte l’accès à la clinique.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextActive ? 'Réactiver' : 'Désactiver'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<AdminBloc>().add(
        AdminStaffStatusRequested(userId: userId, isActive: nextActive),
      );
    }
  }
}

class _AdminClinicScreen extends StatefulWidget {
  const _AdminClinicScreen();

  @override
  State<_AdminClinicScreen> createState() => _AdminClinicScreenState();
}

class _AdminClinicScreenState extends State<_AdminClinicScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  String? _loadedClinicId;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<AdminBloc, AdminState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == AdminRequestStatus.success &&
        current.lastAction == 'updateClinic',
    listener: (context, state) {
      if (state.actionMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.actionMessage!)));
      }
    },
    builder: (context, state) {
      final clinic = state.clinic;
      if (clinic == null) {
        if (state.clinicStatus == AdminRequestStatus.failure) {
          return _AdminMessage(
            title: 'Clinique indisponible',
            message: state.clinicError ?? 'Impossible de charger la clinique.',
            action: 'Réessayer',
            onPressed: () =>
                context.read<AdminBloc>().add(const AdminClinicRequested()),
          );
        }
        return const _AdminLoading();
      }
      if (_loadedClinicId != clinic.id) {
        _loadedClinicId = clinic.id;
        _name.text = clinic.name;
        _address.text = clinic.address;
        _city.text = clinic.city;
      }
      return Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AdminInfoCard(
                      title: clinic.name,
                      subtitle:
                          '${clinic.city} · Code ${clinic.code} · '
                          '${_clinicStatus(clinic.status)}',
                      icon: Icons.local_hospital_outlined,
                    ),
                    if (clinic.phone != null)
                      Text('Téléphone : ${clinic.phone}'),
                    Text('Fuseau horaire : ${clinic.timezone}'),
                    Text(
                      clinic.isListed
                          ? 'Visible dans la recherche de cliniques'
                          : 'Masquée dans la recherche de cliniques',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final hours in clinic.openingHours)
                      Text(
                        '${_weekdayName(hours.weekday)} · '
                        '${hours.open}–${hours.close}',
                      ),
                    if (clinic.openingHours.isEmpty)
                      const Text('Aucun horaire de consultation configuré.'),
                  ],
                ),
              ),
            ),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nom de la clinique',
              ),
              validator: _required,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'Ville'),
              validator: _required,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Adresse'),
              validator: _required,
            ),
            if (state.actionError != null)
              _AdminInlineError(message: state.actionError!),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: state.actionStatus == AdminRequestStatus.loading
                  ? null
                  : () {
                      if (!_formKey.currentState!.validate()) return;
                      context.read<AdminBloc>().add(
                        AdminClinicUpdateRequested(
                          name: _name.text.trim(),
                          address: _address.text.trim(),
                          city: _city.text.trim(),
                          openingHours: clinic.openingHours,
                        ),
                      );
                    },
              child: state.actionStatus == AdminRequestStatus.loading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enregistrer les informations'),
            ),
          ],
        ),
      );
    },
  );
}

class _AdminDoctorsScreen extends StatelessWidget {
  const _AdminDoctorsScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<AdminBloc, AdminState>(
    builder: (context, state) {
      if (state.doctorsStatus == AdminRequestStatus.loading &&
          state.doctors.isEmpty) {
        return const _AdminLoading();
      }
      if (state.doctorsStatus == AdminRequestStatus.failure &&
          state.doctors.isEmpty) {
        return _AdminMessage(
          title: 'Planning indisponible',
          message: state.doctorsError ?? 'Impossible de charger les médecins.',
          action: 'Réessayer',
          onPressed: () => _reloadDoctors(context),
        );
      }
      if (state.doctors.isEmpty) {
        return Column(
          children: [
            const _AdminMessage(
              title: 'Aucun médecin',
              message:
                  'Aucun médecin n’est actuellement associé à cette clinique.',
            ),
            TextButton.icon(
              onPressed: () => _reloadDoctors(context),
              icon: const Icon(Icons.refresh),
              label: const Text('Actualiser'),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.doctorsStatus == AdminRequestStatus.loading)
            const LinearProgressIndicator(),
          if (state.doctorsError != null)
            _AdminInlineError(message: state.doctorsError!),
          for (final doctor in state.doctors)
            Card(
              child: ExpansionTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.medical_services_outlined),
                ),
                title: Text(doctor.fullName),
                subtitle: Text(
                  '${doctor.speciality} · ${doctor.slotMinutes} min/créneau',
                ),
                children: [
                  if (doctor.schedule.isEmpty)
                    const ListTile(
                      title: Text('Aucun horaire de disponibilité'),
                    )
                  else
                    for (final window in doctor.schedule)
                      ListTile(
                        dense: true,
                        title: Text(_weekdayName(window.weekday)),
                        trailing: Text('${window.start}–${window.end}'),
                      ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () => _reloadDoctors(context),
            icon: const Icon(Icons.refresh),
            label: const Text('Actualiser le planning'),
          ),
        ],
      );
    },
  );
}

class _AdminAuditScreen extends StatelessWidget {
  const _AdminAuditScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<AdminBloc, AdminState>(
    builder: (context, state) {
      if (state.auditStatus == AdminRequestStatus.loading &&
          state.auditEntries.isEmpty) {
        return const _AdminLoading();
      }
      if (state.auditStatus == AdminRequestStatus.failure &&
          state.auditEntries.isEmpty) {
        return _AdminMessage(
          title: 'Journal indisponible',
          message: state.auditError ?? 'Impossible de charger le journal.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<AdminBloc>().add(const AdminAuditRequested()),
        );
      }
      if (state.auditEntries.isEmpty) {
        return const _AdminMessage(
          title: 'Aucune activité',
          message: 'Aucune action administrative à afficher.',
        );
      }
      return Column(
        children: [
          for (final entry in state.auditEntries)
            _AdminInfoCard(
              title: entry.action,
              subtitle: [
                if (entry.actorName != null) entry.actorName!,
                if (entry.actorRole != null) entry.actorRole!,
                if (entry.at != null) entry.at!.toLocal().toString(),
              ].join(' · '),
              icon: Icons.history,
            ),
        ],
      );
    },
  );
}

class _AdminSettingsScreen extends StatelessWidget {
  const _AdminSettingsScreen();

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is Authenticated ? authState.user : null;
    return Column(
      children: [
        _AdminInfoCard(
          title: user?.name ?? 'Administrateur',
          subtitle: user?.email ?? '',
          icon: Icons.admin_panel_settings_outlined,
        ),
        const _AdminMessage(
          title: 'Sécurité du compte',
          message:
              'La modification du mot de passe et la fermeture de session '
              'sont disponibles depuis le menu du compte.',
        ),
        OutlinedButton.icon(
          onPressed: () =>
              context.read<AuthBloc>().add(const LogoutRequested()),
          icon: const Icon(Icons.logout),
          label: const Text('Se déconnecter'),
        ),
      ],
    );
  }
}

void _reloadDoctors(BuildContext context) {
  final authState = context.read<AuthBloc>().state;
  final clinicId = authState is Authenticated
      ? authState.user.clinicId ?? ''
      : '';
  if (clinicId.isNotEmpty) {
    context.read<AdminBloc>().add(AdminDoctorsRequested(clinicId));
  }
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Ce champ est requis.' : null;

String _weekdayName(int weekday) => switch (weekday) {
  1 => 'Lundi',
  2 => 'Mardi',
  3 => 'Mercredi',
  4 => 'Jeudi',
  5 => 'Vendredi',
  6 => 'Samedi',
  7 => 'Dimanche',
  _ => 'Jour $weekday',
};

class _AdminMetric extends StatelessWidget {
  const _AdminMetric({
    required this.value,
    required this.label,
    required this.icon,
  });
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _AdminInfoCard extends StatelessWidget {
  const _AdminInfoCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title),
      subtitle: Text(subtitle),
    ),
  );
}

class _AdminLoading extends StatelessWidget {
  const _AdminLoading();
  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}

class _AdminMessage extends StatelessWidget {
  const _AdminMessage({
    required this.title,
    required this.message,
    this.action,
    this.onPressed,
  });
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          const Icon(Icons.admin_panel_settings_outlined, size: 36),
          const SizedBox(height: AppSpacing.xs),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: onPressed, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

class _AdminInlineError extends StatelessWidget {
  const _AdminInlineError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

IconData _roleIcon(String role) => switch (role) {
  'DOCTOR' => Icons.medical_services_outlined,
  'ADMIN' => Icons.admin_panel_settings_outlined,
  _ => Icons.support_agent_outlined,
};

String _roleLabel(String role) => switch (role) {
  'DOCTOR' => 'Médecin',
  'ADMIN' => 'Administrateur',
  _ => 'Réceptionniste',
};

String _clinicStatus(String status) => switch (status) {
  'ACTIVE' => 'Active',
  'PENDING' => 'En attente de validation',
  'SUSPENDED' => 'Suspendue',
  _ => status,
};
