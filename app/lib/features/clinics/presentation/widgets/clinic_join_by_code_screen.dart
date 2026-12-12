import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/clinic.dart';
import '../bloc/clinics_bloc.dart';

class ClinicJoinByCodeScreen extends StatefulWidget {
  const ClinicJoinByCodeScreen({super.key});

  @override
  State<ClinicJoinByCodeScreen> createState() => _ClinicJoinByCodeScreenState();
}

class _ClinicJoinByCodeScreenState extends State<ClinicJoinByCodeScreen> {
  final _codeController = TextEditingController();
  String? _requestedCode;
  String? _validationError;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocListener<AuthBloc, AuthState>(
    listenWhen: (previous, current) =>
        current is Authenticated &&
        current.staffInvitationAccepted &&
        !(previous is Authenticated && previous.staffInvitationAccepted),
    listener: (context, state) {
      final role = (state as Authenticated).user.role;
      context.go(role == 'DOCTOR' ? '/screens/d1' : '/screens/r1');
    },
    child: BlocBuilder<AuthBloc, AuthState>(
      builder: (context, _) => BlocBuilder<ClinicsBloc, ClinicsState>(
        builder: (context, state) {
          final requestedCode = _requestedCode;
          final stateClinic = state is ClinicByCodeLoaded ? state.clinic : null;
          final clinic =
              stateClinic != null &&
                  requestedCode == normalizeClinicCode(_codeController.text)
              ? stateClinic
              : null;
          final loading = state is ClinicByCodeLoading && requestedCode != null;
          final failure =
              state is ClinicByCodeFailure &&
                  requestedCode == normalizeClinicCode(_codeController.text)
              ? state
              : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Saisissez le code à 6 caractères',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Demandez le code à l’accueil de votre clinique ou scannez son QR code.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey('clinic-code-field'),
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                maxLength: 6,
                onChanged: (_) => setState(() {
                  _requestedCode = null;
                  _validationError = null;
                }),
                onSubmitted: (_) => _lookupClinic(),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Code clinique',
                  hintText: 'A1B2C3',
                  prefixIcon: Icon(Icons.key_outlined),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                key: const ValueKey('scan-clinic-code'),
                onPressed: _scanCode,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner un QR'),
              ),
              if (_validationError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                _InlineMessage(message: _validationError!, isError: true),
              ],
              if (failure != null) ...[
                const SizedBox(height: AppSpacing.xs),
                _InlineMessage(
                  message: failure.code == 'NOT_FOUND'
                      ? 'Code introuvable. Vérifiez les 6 caractères.'
                      : failure.message,
                  isError: true,
                ),
              ],
              if (clinic != null) ...[
                const SizedBox(height: AppSpacing.sm),
                _ClinicMatchCard(clinic: clinic),
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                key: const ValueKey('lookup-clinic'),
                onPressed: loading ? null : _lookupClinic,
                child: loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Rechercher la clinique'),
              ),
              if (clinic != null) ...[
                const SizedBox(height: AppSpacing.xs),
                FilledButton.tonal(
                  key: const ValueKey('continue-to-clinic'),
                  onPressed: () => context.go(
                    Uri(
                      path: '/screens/p3',
                      queryParameters: {'clinicId': clinic.id},
                    ).toString(),
                  ),
                  child: const Text('Continuer'),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              const _StaffInvitationEntry(),
            ],
          );
        },
      ),
    ),
  );

  void _lookupClinic() {
    final code = normalizeClinicCode(_codeController.text);
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      setState(() {
        _requestedCode = null;
        _validationError = 'Saisissez un code clinique de 6 caractères.';
      });
      return;
    }

    setState(() {
      _requestedCode = code;
      _validationError = null;
    });
    context.read<ClinicsBloc>().add(ClinicByCodeRequested(code));
  }

  Future<void> _scanCode() async {
    final scanned = await showDialog<String>(
      context: context,
      builder: (_) => const _ClinicCodeScannerDialog(),
    );
    if (!mounted || scanned == null) return;

    final code = clinicCodeFromQrValue(scanned);
    if (code == null) {
      setState(() {
        _requestedCode = null;
        _validationError =
            'Ce QR code ne contient pas un code clinique valide.';
      });
      return;
    }

    _codeController.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
    _lookupClinic();
  }
}

class _StaffInvitationEntry extends StatefulWidget {
  const _StaffInvitationEntry();

  @override
  State<_StaffInvitationEntry> createState() => _StaffInvitationEntryState();
}

class _StaffInvitationEntryState extends State<_StaffInvitationEntry> {
  final _tokenController = TextEditingController();

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, state) {
      if (state is! Authenticated || state.user.role != 'PATIENT') {
        return const SizedBox.shrink();
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Vous avez une invitation du personnel ?',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Connectez-vous avec l’adresse e-mail invitée, puis collez ou scannez le code à usage unique.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const ValueKey('staff-invitation-token-field'),
                controller: _tokenController,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                maxLength: 128,
                onSubmitted: (_) => _acceptInvitation(),
                decoration: const InputDecoration(
                  labelText: 'Code d’invitation',
                  hintText: 'Collez le code ou scannez le QR',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(
                key: const ValueKey('scan-staff-invitation'),
                onPressed: state.staffInvitationLoading
                    ? null
                    : _scanInvitation,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner le QR d’invitation'),
              ),
              if (state.staffInvitationError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                _InlineMessage(
                  message: state.staffInvitationError!,
                  isError: true,
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              FilledButton(
                key: const ValueKey('accept-staff-invitation'),
                onPressed: state.staffInvitationLoading
                    ? null
                    : _acceptInvitation,
                child: state.staffInvitationLoading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Accepter l’invitation'),
              ),
            ],
          ),
        ),
      );
    },
  );

  void _acceptInvitation() {
    context.read<AuthBloc>().add(
      StaffInvitationAcceptanceRequested(_tokenController.text),
    );
  }

  Future<void> _scanInvitation() async {
    final token = await showDialog<String>(
      context: context,
      builder: (_) => const _ClinicCodeScannerDialog(),
    );
    if (!mounted || token == null) return;
    final trimmed = token.trim();
    _tokenController.value = TextEditingValue(
      text: trimmed,
      selection: TextSelection.collapsed(offset: trimmed.length),
    );
  }
}

class _ClinicMatchCard extends StatelessWidget {
  const _ClinicMatchCard({required this.clinic});

  final Clinic clinic;

  @override
  Widget build(BuildContext context) {
    final location = [
      clinic.city,
      clinic.address,
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    final colors = Theme.of(context).colorScheme;

    return Card(
      key: const ValueKey('clinic-code-match'),
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle, color: colors.primary),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${clinic.name} trouvée',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(location),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Text(
    message,
    key: const ValueKey('clinic-code-message'),
    style: TextStyle(
      color: isError ? Theme.of(context).colorScheme.error : null,
    ),
  );
}

class _ClinicCodeScannerDialog extends StatefulWidget {
  const _ClinicCodeScannerDialog();

  @override
  State<_ClinicCodeScannerDialog> createState() =>
      _ClinicCodeScannerDialogState();
}

class _ClinicCodeScannerDialogState extends State<_ClinicCodeScannerDialog> {
  late final MobileScannerController _controller;
  bool _detected = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: SizedBox(
      width: 380,
      height: math.min(500, MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Scanner un code QR',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MobileScanner(
                controller: _controller,
                errorBuilder: (context, error) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Caméra indisponible. Autorisez son accès ou collez le code manuellement.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                onDetect: (capture) {
                  if (_detected) return;
                  final value = capture.barcodes
                      .map((barcode) => barcode.rawValue?.trim())
                      .whereType<String>()
                      .firstWhere(
                        (value) => value.isNotEmpty,
                        orElse: () => '',
                      );
                  if (value.isEmpty) return;
                  _detected = true;
                  Navigator.pop(context, value);
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

String normalizeClinicCode(String value) =>
    value.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

String? clinicCodeFromQrValue(String value) {
  final rawValue = value.trim();
  final uri = Uri.tryParse(rawValue);
  final candidates = <String?>[
    if (uri != null && (uri.hasScheme || rawValue.startsWith('/'))) ...[
      uri.queryParameters['clinicCode'],
      uri.queryParameters['code'],
      if (uri.pathSegments.isNotEmpty) uri.pathSegments.last,
    ] else
      rawValue,
  ];

  for (final candidate in candidates) {
    if (candidate == null) continue;
    final normalized = normalizeClinicCode(candidate);
    if (RegExp(r'^[A-Z0-9]{6}$').hasMatch(normalized)) return normalized;
  }
  return null;
}
