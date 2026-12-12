import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/localization/app_text.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../bloc/clinic_onboarding_bloc.dart';

class ClinicOnboardingScreens extends StatelessWidget {
  const ClinicOnboardingScreens({required this.screenId, super.key});

  final String screenId;

  @override
  Widget build(BuildContext context) => switch (screenId) {
    'm1' => const _ClinicOnboardingWizard(),
    'm2' => const _ClinicOnboardingResult(),
    'm3' => const _ClinicOnboardingResult(isStatus: true),
    _ => const SizedBox.shrink(),
  };
}

class _ClinicOnboardingWizard extends StatefulWidget {
  const _ClinicOnboardingWizard();

  @override
  State<_ClinicOnboardingWizard> createState() => _ClinicOnboardingWizardState();
}

class _ClinicOnboardingWizardState extends State<_ClinicOnboardingWizard> {
  static const _maxLogoBytes = 2 * 1024 * 1024;

  int _currentStep = 1;

  final _formKey = GlobalKey<FormState>();
  final _clinicName = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _adminName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  XFile? _logoFile;
  bool _pickingLogo = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;

  @override
  void dispose() {
    _clinicName.dispose();
    _city.dispose();
    _address.dispose();
    _phone.dispose();
    _adminName.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return BlocConsumer<ClinicOnboardingBloc, ClinicOnboardingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == OnboardingStatus.success,
      listener: (context, state) => context.go('/screens/m2'),
      builder: (context, state) => Form(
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
                    if (_currentStep == 3) _buildStep3(context),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: state.status == OnboardingStatus.loading ? null : _nextStep,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
              ),
              child: state.status == OnboardingStatus.loading
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_currentStep == 3
                      ? appText(context, 'Inscrire ma clinique', 'Register my clinic')
                      : appText(context, 'Continuer', 'Continue')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressIndicator(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
                      appText(context, 'Inscrire ma clinique', 'Register my clinic'),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      _stepSubtitle(_currentStep, context),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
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
              Expanded(child: _ProgressPill(step: 1, currentStep: _currentStep, label: appText(context, '1. Clinique', '1. Clinic'), onTap: () => _goToStep(1))),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: _ProgressPill(step: 2, currentStep: _currentStep, label: appText(context, '2. Admin', '2. Admin'), onTap: () => _goToStep(2))),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: _ProgressPill(step: 3, currentStep: _currentStep, label: appText(context, '3. Résumé', '3. Summary'), onTap: () => _goToStep(3))),
            ],
          ),
        ],
      ),
    );
  }

  void _goToStep(int step) {
    if (step == 3) {
      // Validate step 2 before going to summary
      if (!_formKey.currentState!.validate()) return;
      final email = _email.text.trim();
      if (!email.contains('@')) {
        _formKey.currentState!.validate();
        return;
      }
    }
    setState(() => _currentStep = step);
  }

  String _stepSubtitle(int step, BuildContext context) {
    switch (step) {
      case 1:
        return appText(context, 'Étape 1 sur 3 · Votre clinique', 'Step 1 of 3 · Your clinic');
      case 2:
        return appText(context, 'Étape 2 sur 3 · Administrateur', 'Step 2 of 3 · Administrator');
      case 3:
        return appText(context, 'Étape 3 sur 3 · Récapitulatif', 'Step 3 of 3 · Summary');
      default:
        return '';
    }
  }

  Widget _buildStep1(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionCard(
          title: appText(context, 'Photo de la clinique', 'Clinic photo'),
          child: _LogoPicker(
            logoFile: _logoFile,
            picking: _pickingLogo,
            onPick: _pickLogo,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: appText(context, 'Informations de la clinique', 'Clinic information'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TextField(
                controller: _clinicName,
                label: appText(context, 'Nom de la clinique', 'Clinic name'),
                hint: appText(context, 'Ex : Clinique Espoir', 'Ex: Clinique Espoir'),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _TextField(
                      controller: _city,
                      label: appText(context, 'Ville', 'City'),
                      hint: appText(context, 'Ouagadougou', 'Ouagadougou'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 115,
                    child: _TextField(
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
              _TextField(
                controller: _address,
                label: appText(context, 'Adresse', 'Address'),
                hint: appText(context, 'Quartier, rue...', 'Neighborhood, street...'),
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
        _SectionCard(
          title: appText(context, 'Premier administrateur', 'First administrator'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TextField(
                controller: _adminName,
                label: appText(context, 'Nom complet', 'Full name'),
                hint: appText(context, 'Ex : Ousmane Traoré', 'Ex: Ousmane Traoré'),
              ),
              const SizedBox(height: AppSpacing.md),
              _TextField(
                controller: _email,
                label: appText(context, 'Adresse e-mail', 'Email address'),
                hint: appText(context, 'o.traore@clinique.bf', 'o.traore@clinic.bf'),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpacing.md),
              _TextField(
                controller: _password,
                label: appText(context, 'Mot de passe', 'Password'),
                obscureText: _obscurePassword,
                hint: appText(context, '••••••••', '••••••••'),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? appText(context, 'Afficher le mot de passe', 'Show password')
                      : appText(context, 'Masquer le mot de passe', 'Hide password'),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
                validator: (value) => value == null || value.length < 8
                    ? appText(context, 'Utilisez au moins 8 caractères.', 'Use at least 8 characters.')
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              _TextField(
                controller: _confirmation,
                label: appText(context, 'Confirmation', 'Confirmation'),
                obscureText: _obscureConfirmation,
                hint: appText(context, '••••••••', '••••••••'),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirmation
                      ? appText(context, 'Afficher la confirmation', 'Show confirmation')
                      : appText(context, 'Masquer la confirmation', 'Hide confirmation'),
                  onPressed: () => setState(() => _obscureConfirmation = !_obscureConfirmation),
                  icon: Icon(_obscureConfirmation ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
                validator: (value) => value != _password.text
                    ? appText(context, 'Les mots de passe ne correspondent pas.', 'Passwords do not match.')
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionCard(
          title: appText(context, 'Photo de la clinique', 'Clinic photo'),
          child: _logoPreview,
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: appText(context, 'Votre clinique', 'Your clinic'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryRow(
                label: appText(context, 'Nom', 'Name'),
                value: _clinicName.text.isEmpty ? '—' : _clinicName.text,
              ),
              _SummaryRow(
                label: appText(context, 'Ville', 'City'),
                value: _city.text.isEmpty ? '—' : _city.text,
              ),
              _SummaryRow(
                label: appText(context, 'Adresse', 'Address'),
                value: _address.text.isEmpty ? '—' : _address.text,
              ),
              _SummaryRow(
                label: appText(context, 'Téléphone', 'Phone'),
                value: _phone.text.isEmpty ? '—' : _phone.text,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: appText(context, 'Administrateur', 'Administrator'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryRow(
                label: appText(context, 'Nom', 'Name'),
                value: _adminName.text.isEmpty ? '—' : _adminName.text,
              ),
              _SummaryRow(
                label: appText(context, 'E-mail', 'Email'),
                value: _email.text.isEmpty ? '—' : _email.text,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget get _logoPreview {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.outlineVariant,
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
              color: colors.primaryContainer,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
            ),
            child: _logoFile == null
                ? Center(
                    child: Icon(
                      Icons.local_hospital_outlined,
                      color: colors.onPrimaryContainer,
                      size: 28,
                    ),
                  )
                : Image.file(File(_logoFile!.path), fit: BoxFit.cover),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _logoFile == null
                      ? appText(context, 'Aucune photo', 'No photo')
                      : _logoFile!.name,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.onSurface,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _nextStep() {
    if (_currentStep == 2) {
      if (!_formKey.currentState!.validate()) return;
      final email = _email.text.trim();
      if (!email.contains('@')) {
        _formKey.currentState!.validate();
        return;
      }
    }
    if (_currentStep < 3) {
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

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<ClinicOnboardingBloc>().add(
      ClinicOnboardingSubmitted(
        clinicName: _clinicName.text.trim(),
        city: _city.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        adminName: _adminName.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        confirmPassword: _confirmation.text,
      ),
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
}

class _ProgressPill extends StatelessWidget {
  const _ProgressPill({
    required this.step,
    required this.currentStep,
    required this.label,
    this.onTap,
  });

  final int step;
  final int currentStep;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isActive = step <= currentStep;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.xxs),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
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
  }
}

class _LogoPicker extends StatelessWidget {
  const _LogoPicker({
    required this.logoFile,
    required this.picking,
    required this.onPick,
  });

  final XFile? logoFile;
  final bool picking;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: picking ? null : onPick,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.outlineVariant,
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
                color: colors.primaryContainer,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
              ),
              child: logoFile == null
                  ? Center(
                      child: Icon(
                        Icons.add_a_photo_outlined,
                        color: colors.onPrimaryContainer,
                        size: 28,
                      ),
                    )
                  : Image.file(File(logoFile!.path), fit: BoxFit.cover),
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
                        : logoFile!.name,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.onSurface,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    appText(context, 'JPG ou PNG · Façade ou accueil', 'JPG or PNG · Facade or lobby'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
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
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.required = true,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final bool required;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark ? colors.surfaceContainer : colors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
      ),
      validator: validator ??
          (value) => required && (value == null || value.trim().isEmpty)
              ? appText(context, 'Ce champ est requis.', 'This field is required.')
              : null,
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClinicOnboardingResult extends StatelessWidget {
  const _ClinicOnboardingResult({this.isStatus = false});

  final bool isStatus;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ClinicOnboardingBloc, ClinicOnboardingState>(
        builder: (context, state) {
          final clinic = state.clinic;
          if (state.status == OnboardingStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (clinic == null) {
            return _OnboardingMessage(
              title: isStatus
                  ? appText(context, 'Aucune demande à afficher', 'No request to display')
                  : appText(context, 'Demande absente', 'Request missing'),
              message: appText(
                context,
                'Envoyez d\'abord le formulaire d\'inscription de la clinique.',
                'Submit the clinic registration form first.',
              ),
              action: appText(context, 'Inscrire une clinique', 'Register a clinic'),
              onPressed: () => context.go('/screens/m1'),
            );
          }
          return _OnboardingMessage(
            title: isStatus
                ? appText(context, 'Statut de la clinique', 'Clinic status')
                : appText(context, 'Demande enregistrée', 'Request recorded'),
            message: '${clinic.name} · ${clinic.city}\n'
                '${appText(context, 'Statut', 'Status')} : ${clinic.status} · ${appText(context, 'Code', 'Code')} : ${clinic.code}',
            action: isStatus
                ? appText(context, 'Envoyer une autre demande', 'Submit another request')
                : appText(context, 'Voir le statut', 'View status'),
            onPressed: () =>
                context.go(isStatus ? '/screens/m1' : '/screens/m3'),
          );
        },
      );
}

class _OnboardingMessage extends StatelessWidget {
  const _OnboardingMessage({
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
              Icon(
                Icons.local_hospital_outlined,
                size: 40,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: AppSpacing.md),
                FilledButton(onPressed: onPressed, child: Text(action!)),
              ],
            ],
          ),
        ),
      );
}