import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/localization/app_text.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../theme/presentation/locale_cubit.dart';
import '../../../theme/presentation/theme_cubit.dart';
import '../../domain/entities/platform_entities.dart';
import '../bloc/platform_bloc.dart';

class PlatformScreens extends StatefulWidget {
  const PlatformScreens({required this.screenId, super.key});

  final String screenId;

  @override
  State<PlatformScreens> createState() => _PlatformScreensState();
}

class _PlatformScreensState extends State<PlatformScreens> {
  String? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uri = GoRouterState.of(context).uri;
    final clinicId = uri.queryParameters['clinicId'] ?? '';
    final request = '${widget.screenId}|$clinicId';
    if (request == _lastRequest) return;
    _lastRequest = request;
    final bloc = context.read<PlatformBloc>();
    switch (widget.screenId) {
      case 'sa1':
        bloc.add(const PlatformOverviewRequested());
      case 'sa2':
        bloc.add(const PlatformClinicsRequested());
      case 'sa3':
        if (clinicId.isNotEmpty) {
          bloc.add(PlatformClinicRequested(clinicId));
        }
      case 'sa5':
        bloc.add(const PlatformAuditRequested());
      case 'sa6':
        // Super admin profile - uses auth bloc for user info
        break;
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<PlatformBloc, PlatformState>(
    listenWhen: (previous, current) =>
        (previous.actionStatus != current.actionStatus &&
            current.actionStatus == PlatformRequestStatus.success) ||
        (previous.logoUploadStatus != current.logoUploadStatus &&
            current.logoUploadStatus == PlatformRequestStatus.failure),
    listener: (context, state) {
      final creation = state.creation;
      if (widget.screenId == 'sa4' &&
          state.lastAction == 'createClinic' &&
          state.actionStatus == PlatformRequestStatus.success &&
          creation != null) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(appText(context, 'Clinique créée', 'Clinic created')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(creation.clinic.name),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    appText(
                      context,
                      'Code clinique : ${creation.clinic.code}',
                      'Clinic code: ${creation.clinic.code}',
                    ),
                  ),
                  if (creation.clinic.ownerEmail != null)
                    Text(
                      appText(
                        context,
                        'Administrateur : ${creation.clinic.ownerEmail}',
                        'Administrator: ${creation.clinic.ownerEmail}',
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  if (creation.temporaryPassword.isNotEmpty) ...[
                    Text(
                      appText(
                        context,
                        'Mot de passe temporaire',
                        'Temporary password',
                      ),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              child: SelectableText(
                                creation.temporaryPassword,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: appText(
                              context,
                              'Copier le mot de passe',
                              'Copy password',
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: creation.temporaryPassword),
                              );
                              if (!context.mounted || !dialogContext.mounted) {
                                return;
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    appText(
                                      context,
                                      'Mot de passe copié.',
                                      'Password copied.',
                                    ),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_outlined),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      appText(
                        context,
                        'Conservez-le en lieu sûr. Il ne sera plus affiché après fermeture.',
                        'Save it securely. It will not be shown again after closing.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ] else
                    Text(
                      appText(
                        context,
                        'Le service n\'a pas fourni de mot de passe temporaire.',
                        'The service did not provide a temporary password.',
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(appText(context, 'Terminé', 'Done')),
              ),
            ],
          ),
        ).then((_) {
          if (context.mounted) {
            context.read<PlatformBloc>().add(
              const PlatformCreationResultConsumed(),
            );
          }
        });
        return;
      }
      if (state.logoUploadStatus == PlatformRequestStatus.failure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              appText(
                context,
                'La clinique est créée, mais son logo n\'a pas pu être envoyé. Vous pourrez le réessayer plus tard.',
                'The clinic was created, but its logo could not be uploaded. You can retry later.',
              ),
            ),
          ),
        );
        return;
      }
      if (state.actionMessage != null) {
        final message = switch (state.lastAction) {
          'ACTIVE' => appText(
            context,
            'La clinique a été approuvée.',
            'Clinic approved.',
          ),
          'SUSPENDED' => appText(
            context,
            'La clinique a été suspendue.',
            'Clinic suspended.',
          ),
          'REACTIVATE' => appText(
            context,
            'La clinique a été réactivée.',
            'Clinic reactivated.',
          ),
          _ => state.actionMessage!,
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    },
    builder: (context, state) => switch (widget.screenId) {
      'sa1' => _PlatformOverview(state: state),
      'sa2' => _PlatformClinics(state: state),
      'sa3' => _PlatformClinicDetail(state: state),
      'sa4' => const _PlatformClinicCreation(),
      'sa5' => _PlatformAudit(state: state),
      'sa6' => const _PlatformProfile(),
      _ => const SizedBox.shrink(),
    },
  );
}

class _PlatformOverview extends StatelessWidget {
  const _PlatformOverview({required this.state});
  final PlatformState state;

  @override
  Widget build(BuildContext context) {
    final overview = state.overview;
    if (overview == null) {
      return _PlatformLoadState(
        loading: state.overviewStatus == PlatformRequestStatus.loading,
        error: state.overviewStatus == PlatformRequestStatus.failure
            ? state.error
            : null,
        onRetry: () =>
            context.read<PlatformBloc>().add(const PlatformOverviewRequested()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.overviewStatus == PlatformRequestStatus.loading)
          const LinearProgressIndicator(),
        Row(
          children: [
            Expanded(
              child: _PlatformMetric(
                label: appText(context, 'Cliniques actives', 'Active clinics'),
                value: overview.active,
                icon: Icons.check_circle_outline,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _PlatformMetric(
                label: appText(context, 'En attente', 'Pending'),
                value: overview.pending,
                icon: Icons.hourglass_top,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: _PlatformMetric(
                label: appText(context, 'Suspendues', 'Suspended'),
                value: overview.suspended,
                icon: Icons.pause_circle_outline,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _PlatformMetric(
                label: appText(context, 'Total', 'Total'),
                value: overview.total,
                icon: Icons.domain_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          appText(context, 'Demandes à examiner', 'Requests to review'),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (overview.latestPending.isEmpty)
          _PlatformEmptyState(
            message: appText(
              context,
              'Aucune demande de clinique en attente.',
              'No pending clinic requests.',
            ),
          )
        else
          for (final clinic in overview.latestPending)
            _ClinicTile(
              clinic: clinic,
              onTap: () =>
                  context.go(_platformLocation('sa3', {'clinicId': clinic.id})),
            ),
        const SizedBox(height: AppSpacing.xs),
        FilledButton.icon(
          onPressed: () => context.go('/screens/sa2'),
          icon: const Icon(Icons.list_alt),
          label: Text(
            appText(context, 'Gérer les cliniques', 'Manage clinics'),
          ),
        ),
      ],
    );
  }
}

class _PlatformClinics extends StatelessWidget {
  const _PlatformClinics({required this.state});
  final PlatformState state;

  @override
  Widget build(BuildContext context) {
    if (state.clinicsStatus == PlatformRequestStatus.loading &&
        state.clinics.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.clinicsStatus == PlatformRequestStatus.failure &&
        state.clinics.isEmpty) {
      return _PlatformLoadState(
        loading: false,
        error: state.error,
        onRetry: () =>
            context.read<PlatformBloc>().add(const PlatformClinicsRequested()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.clinicsStatus == PlatformRequestStatus.loading)
          const LinearProgressIndicator(),
        if (state.error != null) _PlatformInlineError(message: state.error!),
        if (state.clinics.isEmpty)
          _PlatformEmptyState(
            message: appText(
              context,
              'Aucune clinique ne correspond à votre recherche.',
              'No clinics match your search.',
            ),
          )
        else
          for (final clinic in state.clinics)
            _ClinicTile(
              clinic: clinic,
              onTap: () =>
                  context.go(_platformLocation('sa3', {'clinicId': clinic.id})),
            ),
        const SizedBox(height: AppSpacing.xs),
        FilledButton.icon(
          onPressed: () => context.go('/screens/sa4'),
          icon: const Icon(Icons.add),
          label: Text(appText(context, 'Créer une clinique', 'Create clinic')),
        ),
        TextButton.icon(
          onPressed: () => context.read<PlatformBloc>().add(
            const PlatformClinicsRequested(),
          ),
          icon: const Icon(Icons.refresh),
          label: Text(appText(context, 'Actualiser', 'Refresh')),
        ),
      ],
    );
  }
}

class _PlatformClinicDetail extends StatelessWidget {
  const _PlatformClinicDetail({required this.state});
  final PlatformState state;

  @override
  Widget build(BuildContext context) {
    final clinicId =
        GoRouterState.of(context).uri.queryParameters['clinicId'] ?? '';
    if (clinicId.isEmpty) {
      return Column(
        children: [
          _PlatformEmptyState(
            message: appText(
              context,
              'Choisissez une clinique pour afficher son dossier.',
              'Select a clinic to view its details.',
            ),
          ),
          FilledButton(
            onPressed: () => context.go('/screens/sa2'),
            child: Text(appText(context, 'Voir les cliniques', 'View clinics')),
          ),
        ],
      );
    }
    final clinic = state.clinic;
    if (clinic == null) {
      return _PlatformLoadState(
        loading: state.clinicStatus == PlatformRequestStatus.loading,
        error: state.clinicStatus == PlatformRequestStatus.failure
            ? state.error
            : null,
        onRetry: () {
          final id =
              GoRouterState.of(context).uri.queryParameters['clinicId'] ?? '';
          if (id.isNotEmpty) {
            context.read<PlatformBloc>().add(PlatformClinicRequested(id));
          }
        },
      );
    }
    final isActive = clinic.status == 'ACTIVE';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clinic.name,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                _PlatformInfo(
                  label: appText(context, 'Statut', 'Status'),
                  value: _statusLabel(context, clinic.status),
                ),
                _PlatformInfo(
                  label: appText(context, 'Ville', 'City'),
                  value: clinic.city,
                ),
                _PlatformInfo(
                  label: appText(context, 'Adresse', 'Address'),
                  value: clinic.address,
                ),
                _PlatformInfo(
                  label: appText(context, 'Code clinique', 'Clinic code'),
                  value: clinic.code,
                ),
                if (clinic.ownerName != null)
                  _PlatformInfo(
                    label: appText(context, 'Responsable', 'Administrator'),
                    value: clinic.ownerName!,
                  ),
                if (clinic.ownerEmail != null)
                  _PlatformInfo(
                    label: appText(context, 'E-mail', 'Email'),
                    value: clinic.ownerEmail!,
                  ),
                if (clinic.statusReason != null)
                  _PlatformInfo(
                    label: appText(context, 'Motif', 'Reason'),
                    value: clinic.statusReason!,
                  ),
              ],
            ),
          ),
        ),
        if (state.error != null) _PlatformInlineError(message: state.error!),
        if (clinic.status != 'PENDING')
          FilledButton.tonal(
            onPressed: state.actionStatus == PlatformRequestStatus.loading
                ? null
                : () => _changeStatus(
                    context,
                    clinic,
                    isActive ? 'SUSPENDED' : 'ACTIVE',
                  ),
            child: Text(
              isActive
                  ? appText(context, 'Suspendre la clinique', 'Suspend clinic')
                  : appText(context, 'Réactiver', 'Reactivate'),
            ),
          ),
        if (clinic.status == 'PENDING')
          FilledButton(
            onPressed: state.actionStatus == PlatformRequestStatus.loading
                ? null
                : () => _changeStatus(context, clinic, 'ACTIVE'),
            child: Text(
              appText(context, 'Approuver la clinique', 'Approve clinic'),
            ),
          ),
        OutlinedButton(
          onPressed: () => context.go('/screens/sa2'),
          child: Text(
            appText(context, 'Retour aux cliniques', 'Back to clinics'),
          ),
        ),
      ],
    );
  }

  void _changeStatus(
    BuildContext context,
    PlatformClinic clinic,
    String status,
  ) {
    context.read<PlatformBloc>().add(
      PlatformClinicStatusRequested(clinicId: clinic.id, status: status),
    );
  }
}

class _PlatformClinicCreation extends StatefulWidget {
  const _PlatformClinicCreation();

  @override
  State<_PlatformClinicCreation> createState() => _PlatformClinicCreationState();
}

class _PlatformClinicCreationState extends State<_PlatformClinicCreation> {
  static const _maxLogoBytes = 2 * 1024 * 1024;

  int _currentStep = 1;
  bool _showResult = false;
  PlatformClinicCreation? _creationResult;

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _adminName = TextEditingController();
  final _adminEmail = TextEditingController();

  XFile? _logoFile;
  bool _pickingLogo = false;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _address.dispose();
    _phone.dispose();
    _adminName.dispose();
    _adminEmail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlatformBloc, PlatformState>(
      builder: (context, state) {
        final isCreating = state.actionStatus == PlatformRequestStatus.loading;
        final isUploadingLogo =
            state.logoUploadStatus == PlatformRequestStatus.loading;

        // Check for creation success and show result view
        if (state.actionStatus == PlatformRequestStatus.success &&
            state.lastAction == 'createClinic' &&
            state.creation != null &&
            !_showResult) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _showResult = true;
                _creationResult = state.creation;
              });
            }
          });
        }

        if (_showResult && _creationResult != null) {
          return _buildResultView(context, _creationResult!);
        }

        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProgressIndicator(context),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_currentStep == 1) _buildStep1(context),
                      if (_currentStep == 2) _buildStep2(context),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: isCreating || isUploadingLogo ? null : _nextStep,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                ),
                child: isCreating || isUploadingLogo
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            isCreating
                                ? appText(context, 'Création…', 'Creating…')
                                : appText(
                                    context,
                                    'Envoi du logo…',
                                    'Uploading logo…',
                                  ),
                          ),
                        ],
                      )
                    : Text(_currentStep == 2
                        ? appText(context, 'Créer la clinique', 'Create clinic')
                        : appText(context, 'Continuer', 'Continue')),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProgressIndicator(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _currentStep > 1 ? _previousStep : () => context.pop(),
                icon: const Icon(Icons.arrow_back),
                tooltip: _currentStep > 1
                    ? appText(context, 'Étape précédente', 'Previous step')
                    : appText(context, 'Retour', 'Back'),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appText(context, 'Créer une clinique', 'Create clinic'),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: _progressPill(step: 1, currentStep: _currentStep, label: appText(context, '1. Clinique', '1. Clinic'))),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: _progressPill(step: 2, currentStep: _currentStep, label: appText(context, '2. Administrateur', '2. Admin'))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep1(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          title: appText(context, 'Photo de la clinique', 'Clinic photo'),
          child: _logoPicker(
            logoFile: _logoFile,
            picking: _pickingLogo,
            onPick: _pickLogo,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _sectionCard(
          title: appText(context, 'Informations de la clinique', 'Clinic information'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _textField(
                controller: _name,
                label: appText(context, 'Nom', 'Name'),
                hint: appText(context, 'Ex : Clinique Espoir', 'Ex: Clinique Espoir'),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _textField(
                      controller: _city,
                      label: appText(context, 'Ville', 'City'),
                      hint: appText(context, 'Ouagadougou', 'Ouagadougou'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _textField(
                      controller: _phone,
                      label: appText(context, 'Téléphone', 'Phone'),
                      hint: appText(context, '+226 25 00 00', '+226 25 00 00'),
                      keyboardType: TextInputType.phone,
                      required: false,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _textField(
                controller: _address,
                label: appText(context, 'Adresse', 'Address'),
                hint: appText(context, 'Secteur 15, Avenue Nkrumah', 'Sector 15, Nkrumah Ave'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          title: appText(context, 'Premier administrateur', 'First administrator'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _textField(
                controller: _adminName,
                label: appText(context, 'Nom complet', 'Full name'),
                hint: appText(context, 'Ex : Ousmane Traoré', 'Ex: Ousmane Traoré'),
              ),
              const SizedBox(height: AppSpacing.md),
              _textField(
                controller: _adminEmail,
                label: appText(context, 'Adresse e-mail', 'Email address'),
                hint: appText(context, 'o.traore@clinique.bf', 'o.traore@clinic.bf'),
                keyboardType: TextInputType.emailAddress,
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _nextStep() {
    if (!_formKey.currentState!.validate()) return;
    if (_currentStep < 2) {
      setState(() => _currentStep++);
    } else {
      _submit();
    }
  }

  void _previousStep() {
    if (_currentStep > 1) {
      setState(() => _currentStep--);
    }
  }

  Widget _sectionCard({required String title, required Widget child}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              child,
            ],
          ),
        ),
      );

  Widget _logoPicker({
    required XFile? logoFile,
    required bool picking,
    required VoidCallback onPick,
  }) =>
      GestureDetector(
        onTap: picking ? null : onPick,
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
              style: BorderStyle.solid,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 72,
                height: 72,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                ),
                child: logoFile == null
                    ? Center(
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                          size: 28,
                        ),
                      )
                    : Image.file(File(logoFile.path), fit: BoxFit.cover),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      logoFile == null
                          ? appText(context, 'Ajouter une photo', 'Add a photo')
                          : logoFile.name,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      appText(context, 'JPG ou PNG · Façade ou accueil', 'JPG or PNG · Facade or lobby'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              if (picking)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    bool required = true,
  }) =>
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: (value) => required && (value == null || value.trim().isEmpty)
            ? appText(context, 'Ce champ est requis.', 'This field is required.')
            : null,
      );

  Widget _progressPill({
    required int step,
    required int currentStep,
    required String label,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isActive = step <= currentStep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 3,
          decoration: BoxDecoration(
            color: isActive ? colors.primary : colors.outlineVariant,
            borderRadius: BorderRadius.circular(9999),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: isActive ? colors.primary : colors.onSurfaceVariant,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              ),
        ),
      ],
    );
  }
  Future<void> _pickLogo() async {
    setState(() => _pickingLogo = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 90,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxLogoBytes) {
        _showLogoError(
          appText(context, 'Le logo ne doit pas dépasser 2 Mo.', 'The logo must be no larger than 2 MB.'),
        );
        return;
      }
      setState(() => _logoFile = file);
    } catch (_) {
      if (mounted) {
        _showLogoError(
          appText(context, 'Impossible d\'ouvrir cette image.', 'Could not open this image.'),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingLogo = false);
    }
  }

  void _showLogoError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildResultView(BuildContext context, PlatformClinicCreation creation) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLowest,
                border: Border(
                  bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.4)),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _resetForm(),
                    icon: const Icon(Icons.arrow_back),
                    tooltip: appText(context, 'Retour', 'Back'),
                  ),
                  Expanded(
                    child: Text(
                      appText(context, 'Créer une clinique', 'Create clinic'),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 48), // Balance the back button
                ],
              ),
            ),
            // Result content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Success icon
                        Container(
                          width: 64,
                          height: 64,
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.secondaryContainer,
                          ),
                          child: Icon(
                            Icons.check_circle,
                            size: 36,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                        // Title
                        Text(
                          appText(context, 'Clinique créée', 'Clinic created'),
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          appText(context, 'Transmettez ce mot de passe temporaire à l\'administrateur.', 'Share this temporary password with the administrator.'),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        // Password card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  appText(context, 'Mot de passe temporaire', 'Temporary password'),
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: colors.outlineVariant),
                                        ),
                                        child: Text(
                                          creation.temporaryPassword,
                                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: colors.primary,
                                                letterSpacing: 1.5,
                                              ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    IconButton(
                                      onPressed: () => _copyPassword(context, creation.temporaryPassword),
                                      icon: const Icon(Icons.content_copy),
                                      tooltip: appText(context, 'Copier le mot de passe', 'Copy password'),
                                      style: IconButton.styleFrom(
                                        backgroundColor: colors.primaryContainer,
                                        foregroundColor: colors.onPrimaryContainer,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                // Warning banner
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: colors.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        size: 18,
                                        color: colors.onTertiaryContainer,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          appText(context, 'Ce mot de passe ne sera plus affiché', 'This password will not be shown again'),
                                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                                color: colors.onTertiaryContainer,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        // Terminer button
                        FilledButton(
                          onPressed: () => _resetForm(),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 56),
                          ),
                          child: Text(appText(context, 'Terminer', 'Done')),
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

  void _copyPassword(BuildContext context, String password) {
    Clipboard.setData(ClipboardData(text: password));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(appText(context, 'Mot de passe copié', 'Password copied'))),
    );
  }

  void _resetForm() {
    setState(() {
      _showResult = false;
      _creationResult = null;
      _currentStep = 1;
      _name.clear();
      _city.clear();
      _address.clear();
      _phone.clear();
      _adminName.clear();
      _adminEmail.clear();
      _logoFile = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final logoFile = _logoFile;
    final logoBytes = await logoFile?.readAsBytes();
    final logoContentType = logoFile != null ? 'image/${logoFile.path.split('.').last}' : null;
    if (!mounted) return;
    context.read<PlatformBloc>().add(
      PlatformClinicCreationRequested(
        name: _name.text.trim(),
        city: _city.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        adminName: _adminName.text.trim(),
        adminEmail: _adminEmail.text.trim(),
        logoBytes: logoBytes,
        logoContentType: logoContentType,
      ),
    );
  }
}

class _PlatformAudit extends StatelessWidget {
  const _PlatformAudit({required this.state});
  final PlatformState state;

  @override
  Widget build(BuildContext context) {
    if (state.auditStatus == PlatformRequestStatus.loading &&
        state.auditEntries.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.auditStatus == PlatformRequestStatus.failure &&
        state.auditEntries.isEmpty) {
      return _PlatformLoadState(
        loading: false,
        error: state.error,
        onRetry: () =>
            context.read<PlatformBloc>().add(const PlatformAuditRequested()),
      );
    }
    if (state.auditEntries.isEmpty) {
      return _PlatformEmptyState(
        message: appText(
          context,
          'Aucune opération enregistrée pour le moment.',
          'No activity recorded yet.',
        ),
      );
    }
    return Column(
      children: [
        for (final entry in state.auditEntries)
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.history)),
              title: Text(entry.action),
                subtitle: Text(
                  [
                    if (entry.actor != null) entry.actor!,
                    if (entry.at != null) entry.at?.toLocal().toString(),
                  ].join(' · '),
                ),
            ),
          ),
      ],
    );
  }
}

class _PlatformMetric extends StatelessWidget {
  const _PlatformMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final int value;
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
            '$value',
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

class _ClinicTile extends StatelessWidget {
  const _ClinicTile({required this.clinic, required this.onTap});
  final PlatformClinic clinic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: (clinic.logoUrl == null || clinic.logoUrl!.isEmpty)
          ? const CircleAvatar(child: Icon(Icons.local_hospital_outlined))
          : CircleAvatar(
              backgroundImage: NetworkImage(clinic.logoUrl!),
              onBackgroundImageError: (_, _) {},
            ),
      title: Text(clinic.name),
      subtitle: Text(
        '${clinic.city} · ${_statusLabel(context, clinic.status)}',
      ),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}

class _PlatformInfo extends StatelessWidget {
  const _PlatformInfo({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _PlatformLoadState extends StatelessWidget {
  const _PlatformLoadState({
    required this.loading,
    required this.onRetry,
    this.error,
  });

  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          if (loading)
            const CircularProgressIndicator()
          else
            const Icon(Icons.cloud_off_outlined, size: 36),
          const SizedBox(height: AppSpacing.xs),
          Text(
            error ??
                appText(
                  context,
                  'Chargement des données de la plateforme…',
                  'Loading platform data…',
                ),
          ),
          if (!loading) ...[
            const SizedBox(height: AppSpacing.xs),
            FilledButton(
              onPressed: onRetry,
              child: Text(appText(context, 'Réessayer', 'Try again')),
            ),
          ],
        ],
      ),
    ),
  );
}

class _PlatformEmptyState extends StatelessWidget {
  const _PlatformEmptyState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}

class _PlatformInlineError extends StatelessWidget {
  const _PlatformInlineError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class _PlatformProfile extends StatelessWidget {
  const _PlatformProfile();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        if (authState is! Authenticated) {
          return const _PlatformLoadState(
            loading: false,
            error: 'Non connecté',
            onRetry: _noop,
          );
        }

        final user = authState.user;

        return MultiBlocListener(
          listeners: [
            BlocListener<ThemeCubit, ThemeMode>(
              listener: (context, state) {},
            ),
            BlocListener<LocaleCubit, Locale>(
              listener: (context, state) {},
            ),
          ],
          child: Scaffold(
            body: Column(
              children: [
                // Sticky header
                _ProfileHeader(user: user),
                // Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.lg + 80), // Extra padding for bottom nav
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Identité
                        _ProfileIdentitySection(user: user),
                        const SizedBox(height: AppSpacing.lg),

                        // Apparence
                        _AppearanceSection(),
                        const SizedBox(height: AppSpacing.lg),

                        // Sécurité
                        _SecuritySection(),
                        const SizedBox(height: AppSpacing.lg),

                        // Déconnexion
                        _LogoutButton(),
                      ],
                    ),
                  ),
                ),
                // Bottom navigation
                _SuperAdminBottomNav(),
              ],
            ),
          ),
        );
      },
    );
  }
}

void _noop() {}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
      child: Row(
        children: [
          // Logo
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.add,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profil',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  'Plateforme',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              'Super Admin',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileIdentitySection extends StatelessWidget {
  const _ProfileIdentitySection({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: const Icon(Icons.admin_panel_settings, size: 24),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Super Admin Plateforme',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        user.email,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.tertiaryContainer,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_user,
                              size: 14,
                              color: colors.onTertiaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Accès plateforme actif',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.onTertiaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeCubit, ThemeMode>(
      builder: (context, themeMode) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Apparence',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _ThemeOption(
                  themeMode: ThemeMode.light,
                  currentThemeMode: themeMode,
                  icon: Icons.light_mode,
                  label: 'Clair',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _ThemeOption(
                  themeMode: ThemeMode.dark,
                  currentThemeMode: themeMode,
                  icon: Icons.dark_mode,
                  label: 'Sombre',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.themeMode,
    required this.currentThemeMode,
    required this.icon,
    required this.label,
  });

  final ThemeMode themeMode;
  final ThemeMode currentThemeMode;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isSelected = currentThemeMode == themeMode;
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => context.read<ThemeCubit>().setThemeMode(themeMode),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected ? colors.primaryContainer.withValues(alpha: 0.5) : colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? colors.primary : colors.outlineVariant,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? colors.primary : colors.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: isSelected ? colors.primary : colors.onSurface,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecuritySection extends StatelessWidget {
  const _SecuritySection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sécurité',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.lock_reset, color: Theme.of(context).colorScheme.primary),
                title: Text('Changer le mot de passe'),
                subtitle: Text('Dernière modification il y a 30 jours'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // Navigate to change password screen
                  // For now, show a snackbar
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Navigation vers changement de mot de passe')),
                  );
                },
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: Icon(Icons.devices, color: Theme.of(context).colorScheme.onSurfaceVariant),
                title: Text('Sessions actives'),
                subtitle: Text('2 appareils · Ouagadougou'),
                trailing: TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Session révoquée')),
                    );
                  },
                  child: Text(
                    'Révoquer',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      onPressed: () => context.read<AuthBloc>().add(const LogoutRequested()),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
        backgroundColor: colors.errorContainer,
        foregroundColor: colors.onErrorContainer,
        shape: const StadiumBorder(), // rounded-full
      ),
      icon: const Icon(Icons.logout),
      label: Text(
        'Se déconnecter',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _SuperAdminBottomNav extends StatelessWidget {
  const _SuperAdminBottomNav();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest.withValues(alpha: 0.95),
        border: Border(
          top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs, AppSpacing.sm, AppSpacing.md),
          child: Row(
            children: [
              _BottomNavItem(
                icon: Icons.home_outlined,
                label: appText(context, 'Accueil', 'Home'),
                onTap: () => context.go('/screens/sa1'),
              ),
              _BottomNavItem(
                icon: Icons.local_hospital_outlined,
                label: appText(context, 'Cliniques', 'Clinics'),
                onTap: () => context.go('/screens/sa2'),
              ),
              _BottomNavItem(
                icon: Icons.history_outlined,
                label: appText(context, 'Journal', 'Journal'),
                onTap: () => context.go('/screens/sa5'),
              ),
              _BottomNavItem(
                icon: Icons.person_outlined,
                label: appText(context, 'Profil', 'Profile'),
                isActive: true,
                onTap: () => context.go('/screens/sa6'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(isActive ? AppSpacing.xs : 0),
                decoration: isActive
                    ? BoxDecoration(
                        color: colors.primaryContainer,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Icon(
                  icon,
                  size: 20,
                  color: isActive ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: isActive ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _platformLocation(String screenId, Map<String, String> query) =>
    Uri(path: '/screens/$screenId', queryParameters: query).toString();

String _statusLabel(BuildContext context, String status) => switch (status) {
  'ACTIVE' => appText(context, 'Active', 'Active'),
  'PENDING' => appText(context, 'En attente', 'Pending'),
  'SUSPENDED' => appText(context, 'Suspendue', 'Suspended'),
  _ => status,
};