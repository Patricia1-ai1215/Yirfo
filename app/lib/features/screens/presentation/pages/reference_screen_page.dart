import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../core/platform/reference_web_bridge_stub.dart'
    if (dart.library.html) '../../../../core/platform/reference_web_bridge_web.dart';
import '../../../../core/ui/app_material.dart';
import '../../../admin/presentation/bloc/admin_bloc.dart';
import '../../../admin/domain/entities/admin_entities.dart';
import '../../../appointments/presentation/bloc/patient_appointments_bloc.dart';
import '../../../appointments/domain/entities/appointment_entities.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../clinics/presentation/bloc/clinics_bloc.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../../../doctor/presentation/bloc/doctor_bloc.dart';
import '../../../doctor/domain/entities/doctor_entities.dart';
import '../../../onboarding/presentation/bloc/clinic_onboarding_bloc.dart';
import '../../../platform/domain/entities/platform_entities.dart';
import '../../../platform/presentation/bloc/platform_bloc.dart';
import '../../../reception/presentation/bloc/reception_bloc.dart';
import '../../../reception/presentation/widgets/qr_check_in_scanner_dialog.dart';
import '../../../tickets/presentation/bloc/patient_ticket_bloc.dart';
import '../../../theme/presentation/theme_cubit.dart';

class ReferenceScreenPage extends StatefulWidget {
  const ReferenceScreenPage({
    required this.screenId,
    required this.darkMode,
    this.resetToken,
    this.clinicId,
    this.clinicCode,
    this.clinicName,
    this.appointmentId,
    this.userId,
    this.doctorId,
    this.itemId,
    this.itemType,
    this.date,
    this.startTime,
    super.key,
  });

  final String screenId;
  final bool darkMode;
  final String? resetToken;
  final String? clinicId;
  final String? clinicCode;
  final String? clinicName;
  final String? appointmentId;
  final String? userId;
  final String? doctorId;
  final String? itemId;
  final String? itemType;
  final String? date;
  final String? startTime;

  @override
  State<ReferenceScreenPage> createState() => _ReferenceScreenPageState();
}

class _ReferenceScreenPageState extends State<ReferenceScreenPage> {
  static Future<Map<String, dynamic>>? _screens;

  WebViewController? _controller;
  Object? _loadError;
  late final void Function() _removeWebBridge;
  String? _selectedDateOverride;

  String get _selectedDate => _selectedDateOverride ?? widget.date ?? _today();

  @override
  void initState() {
    super.initState();
    _removeWebBridge = registerReferenceWebBridge(_handleWebBridgeMessage);
    _loadReference();
  }

  @override
  void didUpdateWidget(covariant ReferenceScreenPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) _selectedDateOverride = null;
    if (oldWidget.screenId != widget.screenId ||
        oldWidget.darkMode != widget.darkMode ||
        oldWidget.resetToken != widget.resetToken ||
        oldWidget.clinicId != widget.clinicId ||
        oldWidget.clinicCode != widget.clinicCode ||
        oldWidget.clinicName != widget.clinicName ||
        oldWidget.appointmentId != widget.appointmentId ||
        oldWidget.userId != widget.userId ||
        oldWidget.doctorId != widget.doctorId ||
        oldWidget.date != widget.date ||
        oldWidget.startTime != widget.startTime) {
      _loadReference();
    }
  }

  Future<void> _loadReference() async {
    setState(() {
      _controller = null;
      _loadError = null;
    });

    try {
      final screens = await (_screens ??= _readScreens());
      final mode = widget.darkMode ? 'dark' : 'light';
      final template = screens['${widget.screenId}:$mode'];
      if (template is! String) {
        throw StateError('Écran de référence introuvable : ${widget.screenId}');
      }

      final logo = await rootBundle.load('assets/reference_logo.png');
      final logoData = base64Encode(
        logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes),
      );
      final html = template
          .replaceAll(
            '__YIRFO_REFERENCE_LOGO__',
            'data:image/png;base64,$logoData',
          )
          .replaceFirst(
            '</body>',
            '${_interactionScript(widget.screenId, widget.resetToken, widget.clinicCode, widget.clinicName)}</body>',
          );

      final controller = WebViewController();
      if (!kIsWeb) {
        await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
        await controller.addJavaScriptChannel(
          'YirfoBridge',
          onMessageReceived: _handleBridgeMessage,
        );
      }
      await controller.loadHtmlString(html);

      if (mounted) {
        setState(() => _controller = controller);
        _requestPageData();
        final clinicCode = widget.clinicCode;
        if (widget.screenId == 'm2' && clinicCode != null) {
          await _replaceSvgWithQr(
            selector: 'main svg[aria-label^="QR Code"]',
            data: clinicCode,
            label: 'QR Code $clinicCode',
          );
        }
        if (!mounted) return;
        final state = context.read<AuthBloc>().state;
        if (state is AuthUnauthenticated && state.message != null) {
          _showStatus(state.message!, error: true);
        }
      }
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  @override
  void dispose() {
    _removeWebBridge();
    super.dispose();
  }

  static Future<Map<String, dynamic>> _readScreens() async {
    final asset = await rootBundle.load('assets/reference_screens.json');
    final bytes = asset.buffer.asUint8List(
      asset.offsetInBytes,
      asset.lengthInBytes,
    );
    final json = utf8.decode(bytes);
    return jsonDecode(json) as Map<String, dynamic>;
  }

  void _handleBridgeMessage(JavaScriptMessage message) {
    _handleBridgePayload(message.message);
  }

  void _handleWebBridgeMessage(String message) {
    if (!mounted) return;
    _handleBridgePayload(message);
  }

  void _handleBridgePayload(String message) {
    final payload = jsonDecode(message) as Map<String, dynamic>;
    final type = payload['type'];
    if (type == 'navigate' && payload['path'] is String) {
      context.go(payload['path'] as String);
      return;
    }
    if (type == 'theme' && payload['mode'] is String) {
      context.read<ThemeCubit>().setThemeMode(switch (payload['mode']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      });
      return;
    }
    if (type == 'logout') {
      context.read<AuthBloc>().add(const LogoutRequested());
      return;
    }
    if (type == 'submit' && payload['values'] is List) {
      final screenId = payload['screenId']?.toString() ?? widget.screenId;
      if (const {'2', '3', '4', '5', '6'}.contains(screenId)) {
        _submitReferenceForm((payload['values'] as List).cast<String>());
      } else {
        _submitWorkflow(screenId, (payload['values'] as List).cast<String>());
      }
      return;
    }
    if (type == 'action' && payload['action'] is String) {
      final values = payload['values'] is List
          ? (payload['values'] as List)
                .map((value) => value.toString())
                .toList()
          : const <String>[];
      _handleWorkflowAction(
        payload['screenId']?.toString() ?? widget.screenId,
        payload['action'] as String,
        values,
      );
    }
  }

  void _requestPageData() {
    _syncAuthenticatedUser();
    final user = context.read<AuthBloc>().state;
    final activeClinicId =
        widget.clinicId ?? (user is Authenticated ? user.user.clinicId : null);
    switch (widget.screenId) {
      case 'p2':
        context.read<ClinicsBloc>().add(const ClinicsRequested());
      case 'p8':
        if (activeClinicId == null) {
          context.read<ClinicsBloc>().add(const ClinicsRequested());
        }
      case 'p3':
        if (widget.clinicId != null) {
          context.read<PatientAppointmentsBloc>().add(
            ClinicAppointmentContextRequested(widget.clinicId!),
          );
        }
      case 'p4':
        if (widget.clinicId != null && widget.doctorId != null) {
          context.read<PatientAppointmentsBloc>().add(
            AppointmentSlotsRequested(
              clinicId: widget.clinicId!,
              doctorId: widget.doctorId!,
              date: _selectedDate,
            ),
          );
        }
      case 'p5':
        final state = context.read<PatientAppointmentsBloc>().state;
        final doctor = state.doctors.where(
          (item) => item.id == widget.doctorId,
        );
        _syncReferenceData({
          'selectedDate': widget.date,
          'startTime': widget.startTime,
          if (doctor.isNotEmpty)
            'doctor': {
              'fullName': doctor.first.fullName,
              'speciality': doctor.first.speciality,
            },
          if (state.clinic case final clinic?) 'clinicName': clinic.name,
        });
      case 'p6':
      case 'p1':
        context.read<PatientAppointmentsBloc>().add(
          const MyAppointmentsRequested(),
        );
      case 'p7':
        if (widget.appointmentId != null) {
          context.read<PatientAppointmentsBloc>().add(
            AppointmentQrRequested(widget.appointmentId!),
          );
        }
      case 'p13':
      case 'p14':
        context.read<PatientAppointmentsBloc>().add(
          const MyAppointmentsRequested(),
        );
        context.read<ClinicsBloc>().add(const ClinicsRequested());
      case 'p9':
      case 'p10':
      case 'p11':
      case 'p12':
        if (activeClinicId != null) {
          context.read<PatientTicketBloc>().add(
            PatientTicketRequested(clinicId: activeClinicId),
          );
        }
      case 'd1':
      case 'd2':
      case 'd3':
      case 'd4':
        context.read<DoctorBloc>().add(const DoctorTodayRequested());
      case 'd5':
        context.read<DoctorBloc>().add(const DoctorHistoryRequested());
      case 'r1':
      case 'r4':
      case 'r5':
        if (activeClinicId != null) {
          context.read<ReceptionBloc>()
            ..add(ReceptionQueueRequested(activeClinicId))
            ..add(ReceptionArrivalsRequested(activeClinicId));
        }
      case 'r3':
        if (activeClinicId != null) {
          context.read<ReceptionBloc>().add(
            ReceptionArrivalsRequested(activeClinicId),
          );
        }
      case 'a1':
        context.read<AdminBloc>().add(const AdminOverviewRequested());
      case 'a2':
      case 'a4':
        context.read<AdminBloc>().add(const AdminStaffRequested());
      case 'a5':
        context.read<AdminBloc>().add(const AdminClinicRequested());
      case 'a6':
        if (activeClinicId != null) {
          context.read<AdminBloc>().add(AdminDoctorsRequested(activeClinicId));
        }
        _syncReferenceData(
          _adminDoctorsReferenceData(context.read<AdminBloc>().state),
        );
      case 'a7':
        context.read<AdminBloc>().add(const AdminAuditRequested());
      case 'sa1':
        context.read<PlatformBloc>().add(const PlatformOverviewRequested());
      case 'sa2':
        context.read<PlatformBloc>().add(const PlatformClinicsRequested());
      case 'sa3':
        if (widget.clinicId != null) {
          context.read<PlatformBloc>().add(
            PlatformClinicRequested(widget.clinicId!),
          );
        }
      case 'sa5':
        context.read<PlatformBloc>().add(const PlatformAuditRequested());
    }
  }

  void _syncAuthenticatedUser() {
    final state = context.read<AuthBloc>().state;
    if (state is! Authenticated) return;
    _syncReferenceData({
      'user': {
        'name': state.user.name,
        'email': state.user.email,
        'role': state.user.role,
        'clinicId': state.user.clinicId,
        'isOwner': state.user.isOwner,
      },
    });
  }

  Map<String, Object?> _adminDoctorsReferenceData(AdminState state) => {
    'selectedDoctorId': widget.doctorId,
    'doctors': state.doctors
        .map(
          (doctor) => {
            'id': doctor.id,
            'fullName': doctor.fullName,
            'speciality': doctor.speciality,
            'slotMinutes': doctor.slotMinutes,
            'schedule': doctor.schedule
                .map(
                  (window) => {
                    'weekday': window.weekday,
                    'start': window.start,
                    'end': window.end,
                  },
                )
                .toList(growable: false),
          },
        )
        .toList(growable: false),
  };

  void _submitReferenceForm(List<String> values) {
    switch (widget.screenId) {
      case '2':
        if (values.length >= 2) {
          context.read<AuthBloc>().add(
            LoginSubmitted(email: values[0].trim(), password: values[1]),
          );
        }
      case '3':
        if (values.length >= 4 && values[2] == values[3]) {
          context.read<AuthBloc>().add(
            RegistrationSubmitted(
              name: values[0].trim(),
              email: values[1].trim(),
              password: values[2],
            ),
          );
        } else {
          _showStatus(
            'Vérifiez les informations et les mots de passe.',
            error: true,
          );
        }
      case '4':
        if (values.isNotEmpty) {
          context.read<AuthBloc>().add(
            PasswordResetRequested(values.first.trim()),
          );
        }
      case '5':
        if (values.length >= 2 && values[0] == values[1]) {
          context.read<AuthBloc>().add(
            PasswordResetSubmitted(
              token: widget.resetToken ?? '',
              password: values[0],
            ),
          );
        } else {
          _showStatus('Les mots de passe ne correspondent pas.', error: true);
        }
      case '6':
        if (values.length >= 2 && values[0] == values[1]) {
          context.read<AuthBloc>().add(
            ChangePasswordSubmitted(newPassword: values[0]),
          );
        } else {
          _showStatus('Les mots de passe ne correspondent pas.', error: true);
        }
    }
  }

  void _submitWorkflow(String screenId, List<String> values) {
    switch (screenId) {
      case 'm1':
        if (values.length < 8) {
          _showStatus(
            'Complétez les informations de la clinique et du responsable.',
            error: true,
          );
          return;
        }
        context.read<ClinicOnboardingBloc>().add(
          ClinicOnboardingSubmitted(
            clinicName: values[0],
            city: values[1],
            phone: values[2],
            address: values[3],
            adminName: values[4],
            email: values[5],
            password: values[6],
            confirmPassword: values[7],
          ),
        );
      case 'm4':
        if (values.isEmpty || values.first.trim().isEmpty) {
          _showStatus('Saisissez un code clinique.', error: true);
          return;
        }
        context.read<ClinicsBloc>().add(
          ClinicByCodeRequested(values.first.trim()),
        );
      case 'sa4':
        if (values.length < 6) {
          _showStatus(
            'Complétez la clinique et les coordonnées de son administrateur.',
            error: true,
          );
          return;
        }
        context.read<PlatformBloc>().add(
          PlatformClinicCreationRequested(
            name: values[0],
            city: values[1],
            phone: values[2],
            address: values[3],
            adminName: values[4],
            adminEmail: values[5],
          ),
        );
      case 'a3':
        if (values.length < 3) {
          _showStatus('Complétez le nom, l’e-mail et le rôle.', error: true);
          return;
        }
        final role = values.firstWhere(
          (value) => const {
            'ADMIN',
            'Administrateur',
            'DOCTOR',
            'Médecin',
            'RECEPTIONIST',
            'Réceptionniste',
          }.contains(value),
          orElse: () => 'RECEPTIONIST',
        );
        final normalizedRole = switch (role.toLowerCase()) {
          'admin' || 'administrateur' => 'ADMIN',
          'doctor' || 'médecin' => 'DOCTOR',
          _ => 'RECEPTIONIST',
        };
        context.read<AdminBloc>().add(
          AdminStaffCreationRequested(
            name: values[0],
            email: values[1],
            role: normalizedRole,
            speciality: normalizedRole == 'DOCTOR' && values.length > 3
                ? values[3]
                : null,
          ),
        );
      case 'a5':
        final fields = values.skip(1).toList(growable: false);
        if (fields.length < 12 ||
            fields[0].trim().isEmpty ||
            fields[1].trim().isEmpty ||
            fields[2].trim().isEmpty) {
          _showStatus('Complétez le nom, l’adresse et la ville.', error: true);
          return;
        }
        final openingHours = <AdminOpeningHours>[];
        if (fields[9] == 'true') {
          for (var weekday = 1; weekday <= 5; weekday++) {
            openingHours.add(
              AdminOpeningHours(
                weekday: weekday,
                open: fields[3],
                close: fields[4],
              ),
            );
          }
        }
        if (fields[10] == 'true') {
          openingHours.add(
            AdminOpeningHours(weekday: 6, open: fields[5], close: fields[6]),
          );
        }
        if (fields[11] == 'true') {
          openingHours.add(
            AdminOpeningHours(weekday: 0, open: fields[7], close: fields[8]),
          );
        }
        context.read<AdminBloc>().add(
          AdminClinicUpdateRequested(
            name: fields[0],
            address: fields[1],
            city: fields[2],
            openingHours: openingHours,
          ),
        );
      case 'r2':
        final clinicId = _activeClinicId;
        if (clinicId == null || values.isEmpty || values.first.trim().isEmpty) {
          _showStatus(
            'Le nom du patient et la clinique sont requis.',
            error: true,
          );
          return;
        }
        context.read<ReceptionBloc>().add(
          ReceptionWalkInRequested(
            clinicId: clinicId,
            fullName: values[0],
            phone: values.length > 1 ? values[1] : null,
          ),
        );
      default:
        if (_screenSubmitRoutes[screenId] case final path?) {
          context.go(path);
        }
    }
  }

  void _handleWorkflowAction(
    String screenId,
    String action,
    List<String> values,
  ) {
    final clinicId = _activeClinicId;
    switch (action) {
      case 'activateTicket':
        if (clinicId == null) {
          _chooseClinic(destination: 'p8');
          return;
        }
        context.read<PatientTicketBloc>().add(
          PatientTicketActivationRequested(clinicId),
        );
      case 'confirmCancelTicket':
        context.go(
          '/screens/p12'
          '${clinicId == null ? '' : '?clinicId=${Uri.encodeQueryComponent(clinicId)}'}',
        );
      case 'cancelTicket':
        context.read<PatientTicketBloc>().add(
          PatientTicketCancellationRequested(clinicId: clinicId),
        );
      case 'chooseClinic':
        _chooseClinic(
          preferredText: values.isEmpty ? '' : values.first,
          clinicId: values.isEmpty ? null : values.first,
          destination: 'p3',
        );
      case 'openQrScanner':
        _openQrScanner();
      case 'openPlatformClinic':
        _openPlatformClinic(values.isEmpty ? '' : values.first);
      case 'filterPlatformClinics':
        context.read<PlatformBloc>().add(
          PlatformClinicsRequested(query: values.length > 1 ? values[1] : null),
        );
      case 'auditValidations':
        context.read<PlatformBloc>().add(
          const PlatformAuditRequested(action: 'CLINIC_APPROVED'),
        );
      case 'auditSuspensions':
        context.read<PlatformBloc>().add(
          const PlatformAuditRequested(action: 'CLINIC_SUSPENDED'),
        );
      case 'auditCreations':
        context.read<PlatformBloc>().add(
          const PlatformAuditRequested(action: 'CLINIC_CREATED'),
        );
      case 'auditQueue':
        context.read<AdminBloc>().add(
          const AdminAuditRequested(action: 'CALL_NEXT'),
        );
      case 'auditSchedule':
        context.read<AdminBloc>().add(
          const AdminAuditRequested(action: 'SCHEDULE_UPDATED'),
        );
      case 'auditSecurity':
        context.read<AdminBloc>().add(
          const AdminAuditRequested(action: 'PASSWORD_RESET'),
        );
      case 'callNext':
        if (clinicId == null) {
          _showStatus(
            'Aucune clinique n’est associée à ce compte.',
            error: true,
          );
          return;
        }
        context.read<ReceptionBloc>().add(
          ReceptionCallNextRequested(clinicId: clinicId),
        );
      case 'pauseQueue':
      case 'resumeQueue':
        if (clinicId == null) {
          _showStatus(
            'Aucune clinique n’est associée à ce compte.',
            error: true,
          );
          return;
        }
        context.read<ReceptionBloc>().add(
          ReceptionQueuePauseRequested(
            clinicId: clinicId,
            paused: action == 'pauseQueue',
            reason: values.isEmpty ? null : values.last,
          ),
        );
      case 'createStaff':
      case 'createWalkIn':
        _submitWorkflow(screenId, values);
      case 'saveClinic':
        _submitWorkflow(screenId, values);
      case 'saveDoctorSchedule':
        _saveDoctorSchedule(values);
      case 'chooseAdminDoctor':
        _chooseAdminDoctor();
      case 'setStaffActive':
        _setStaffActive(values, isActive: true);
      case 'disableStaff':
        _setStaffActive(values, isActive: false);
      case 'chooseDoctor':
        _chooseDoctor(values);
      case 'selectAppointmentDate':
        final selectedDate = values.isEmpty ? null : values.first;
        if (selectedDate == null ||
            !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(selectedDate) ||
            widget.clinicId == null ||
            widget.doctorId == null) {
          return;
        }
        setState(() => _selectedDateOverride = selectedDate);
        context.read<PatientAppointmentsBloc>().add(
          AppointmentSlotsRequested(
            clinicId: widget.clinicId!,
            doctorId: widget.doctorId!,
            date: selectedDate,
          ),
        );
      case 'selectSlot':
        final label = values.isEmpty ? '' : values.first;
        final timeMatch = RegExp(r'\b\d{2}:\d{2}\b').firstMatch(label);
        final availableSlots = context
            .read<PatientAppointmentsBloc>()
            .state
            .slots
            .where((slot) => slot.available)
            .toList(growable: false);
        final requestedTime = timeMatch?.group(0);
        final selectedTime = requestedTime == null
            ? (availableSlots.isEmpty ? null : availableSlots.first.startTime)
            : availableSlots
                  .where((slot) => slot.startTime == requestedTime)
                  .firstOrNull
                  ?.startTime;
        final clinicId = widget.clinicId;
        final doctorId = widget.doctorId;
        if (clinicId == null || doctorId == null || selectedTime == null) {
          _showStatus(
            'Choisissez un médecin et un créneau disponible.',
            error: true,
          );
          return;
        }
        final date = _selectedDate;
        context.go(
          '/screens/p5?clinicId=${Uri.encodeQueryComponent(clinicId)}'
          '&doctorId=${Uri.encodeQueryComponent(doctorId)}'
          '&date=${Uri.encodeQueryComponent(date)}'
          '&startTime=${Uri.encodeQueryComponent(selectedTime)}',
        );
      case 'markPatientDone':
      case 'markPatientAbsent':
        if (values.length < 2 || values.first.isEmpty || values[1].isEmpty) {
          _showStatus('Sélectionnez un patient.', error: true);
          return;
        }
        context.read<DoctorBloc>().add(
          DoctorStatusesSubmitted([
            DoctorStatusChange(
              type: values[1],
              id: values.first,
              status: action == 'markPatientDone' ? 'DONE' : 'NO_SHOW',
            ),
          ]),
        );
      case 'markSelectedDone':
      case 'markSelectedAbsent':
        final changes = <DoctorStatusChange>[];
        for (var index = 0; index + 1 < values.length; index += 2) {
          final type = values[index];
          final id = values[index + 1];
          if (type.isEmpty || id.isEmpty) continue;
          changes.add(
            DoctorStatusChange(
              type: type,
              id: id,
              status: action == 'markSelectedDone' ? 'DONE' : 'NO_SHOW',
            ),
          );
        }
        if (changes.isEmpty) {
          _showStatus('Sélectionnez au moins un patient.', error: true);
          return;
        }
        context.read<DoctorBloc>().add(DoctorStatusesSubmitted(changes));
      case 'undoDoctorBatch':
        final batchId = context.read<DoctorBloc>().state.lastBatchId;
        if (batchId == null || batchId.isEmpty) {
          _showStatus('Aucune action groupée à annuler.', error: true);
          return;
        }
        context.read<DoctorBloc>().add(DoctorBatchUndoRequested(batchId));
      case 'bookAppointment':
        if (widget.doctorId == null ||
            widget.date == null ||
            widget.startTime == null) {
          _showStatus(
            'Les informations du créneau sont manquantes.',
            error: true,
          );
          return;
        }
        context.read<PatientAppointmentsBloc>().add(
          AppointmentBookingRequested(
            doctorId: widget.doctorId!,
            date: widget.date!,
            startTime: widget.startTime!,
          ),
        );
      case 'showAppointmentQr':
        final appointments = context
            .read<PatientAppointmentsBloc>()
            .state
            .appointments;
        final appointmentId =
            (values.isNotEmpty ? values.first : null) ??
            widget.appointmentId ??
            (appointments.isEmpty ? null : appointments.first.id);
        if (appointmentId == null) {
          _showStatus('Aucun rendez-vous disponible.', error: true);
          return;
        }
        context.go(
          '/screens/p7?appointmentId=${Uri.encodeQueryComponent(appointmentId)}',
        );
      case 'requestAppointmentQr':
        final id = widget.appointmentId;
        if (id == null) {
          _showStatus('Sélectionnez un rendez-vous.', error: true);
          return;
        }
        context.read<PatientAppointmentsBloc>().add(AppointmentQrRequested(id));
      case 'requestCancelAppointment':
        final id = values.isNotEmpty ? values.first : null;
        if (id == null || id.isEmpty) {
          _showStatus('Sélectionnez un rendez-vous.', error: true);
          return;
        }
        context.go('/screens/p7?appointmentId=${Uri.encodeQueryComponent(id)}');
      case 'cancelAppointment':
        final id = widget.appointmentId;
        if (id == null) {
          _showStatus('Sélectionnez un rendez-vous.', error: true);
          return;
        }
        context.read<PatientAppointmentsBloc>().add(
          AppointmentCancellationRequested(id),
        );
      case 'approveClinic':
        if (widget.clinicId == null) {
          _showStatus(
            'Sélectionnez une clinique avant de continuer.',
            error: true,
          );
          return;
        }
        context.read<PlatformBloc>().add(
          PlatformClinicStatusRequested(
            clinicId: widget.clinicId!,
            status: 'ACTIVE',
          ),
        );
      case 'suspendClinic':
        if (widget.clinicId == null || values.isEmpty) {
          _showStatus('Un motif de suspension est obligatoire.', error: true);
          return;
        }
        context.read<PlatformBloc>().add(
          PlatformClinicStatusRequested(
            clinicId: widget.clinicId!,
            status: 'SUSPENDED',
            reason: values.last,
          ),
        );
      case 'reactivateClinic':
        if (widget.clinicId == null) return;
        context.read<PlatformBloc>().add(
          PlatformClinicStatusRequested(
            clinicId: widget.clinicId!,
            status: 'REACTIVATE',
          ),
        );
      case 'createClinic':
        _submitWorkflow(screenId, values);
    }
  }

  Future<void> _openQrScanner() async {
    final clinicId = _activeClinicId;
    if (clinicId == null) {
      _showStatus('Sélectionnez une clinique avant de scanner.', error: true);
      return;
    }
    final token = await showQrCheckInScanner(context);
    if (!mounted || token == null || token.trim().isEmpty) return;
    context.read<ReceptionBloc>().add(
      ReceptionQrCheckInRequested(clinicId: clinicId, token: token.trim()),
    );
  }

  Future<void> _chooseDoctor(List<String> values) async {
    final clinicId = widget.clinicId;
    if (clinicId == null) {
      _showStatus(
        'Chargez une clinique active et ses médecins avant de continuer.',
        error: true,
      );
      return;
    }
    final appointmentsBloc = context.read<PatientAppointmentsBloc>();
    var state = appointmentsBloc.state;
    if (state.clinic?.id != clinicId ||
        state.doctorsStatus != RequestStatus.success) {
      if (state.doctorsStatus != RequestStatus.loading ||
          state.clinic?.id != clinicId) {
        appointmentsBloc.add(ClinicAppointmentContextRequested(clinicId));
      }
      try {
        state = await appointmentsBloc.stream
            .firstWhere(
              (value) =>
                  value.doctorsStatus == RequestStatus.failure ||
                  (value.clinic?.id == clinicId &&
                      value.doctorsStatus == RequestStatus.success),
            )
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        _showStatus('Impossible de charger les médecins.', error: true);
        return;
      }
    }
    if (!mounted) return;
    if (state.doctorsStatus != RequestStatus.success ||
        state.clinic?.id != clinicId) {
      _showStatus(
        state.doctorsError ?? 'Impossible de charger les médecins.',
        error: true,
      );
      return;
    }
    final doctors = state.doctors;
    if (doctors.isEmpty) {
      _showStatus(
        'Aucun médecin n’est disponible dans cette clinique.',
        error: true,
      );
      return;
    }
    final requestedDoctorId = values.firstOrNull;
    final selectedDoctor = doctors.where(
      (item) => item.id == requestedDoctorId,
    );
    final doctor = selectedDoctor.isNotEmpty
        ? selectedDoctor.first
        : await showDialog<ClinicDoctor>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Choisir un médecin'),
              content: SizedBox(
                width: 380,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final doctor in doctors)
                      ListTile(
                        title: Text(doctor.fullName),
                        subtitle: Text(doctor.speciality),
                        onTap: () => Navigator.pop(context, doctor),
                      ),
                  ],
                ),
              ),
            ),
          );
    if (!mounted || doctor == null) return;
    final date = _today();
    context.go(
      '/screens/p4?clinicId=${Uri.encodeQueryComponent(clinicId)}'
      '&doctorId=${Uri.encodeQueryComponent(doctor.id)}'
      '&date=$date',
    );
  }

  Future<void> _chooseClinic({
    String preferredText = '',
    String? clinicId,
    required String destination,
  }) async {
    final clinicBloc = context.read<ClinicsBloc>();
    var state = clinicBloc.state;
    if (state is! ClinicsLoaded) {
      if (state is! ClinicsLoading) {
        clinicBloc.add(const ClinicsRequested());
      }
      try {
        state = await clinicBloc.stream
            .firstWhere(
              (value) => value is ClinicsLoaded || value is ClinicsFailure,
            )
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        state = const ClinicsInitial();
      }
    }
    if (!mounted) return;
    final loadedState = state;
    if (loadedState is! ClinicsLoaded || loadedState.clinics.isEmpty) {
      _showStatus(
        'Aucune clinique active n’est disponible. Réessayez dans un instant.',
        error: true,
      );
      return;
    }
    final normalized = preferredText.toLowerCase();
    Clinic? clinicByReference;
    for (final candidate in loadedState.clinics) {
      final name = candidate.name.toLowerCase();
      if (candidate.id == clinicId ||
          candidate.id == preferredText ||
          (normalized.isNotEmpty &&
              (normalized.contains(name) || name.contains(normalized)))) {
        clinicByReference = candidate;
        break;
      }
    }
    final clinic =
        clinicByReference ??
        await showDialog<Clinic>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Choisir une clinique active'),
            content: SizedBox(
              width: 380,
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final clinic in loadedState.clinics)
                    ListTile(
                      title: Text(clinic.name),
                      subtitle: Text('${clinic.city} · ${clinic.address}'),
                      onTap: () => Navigator.pop(context, clinic),
                    ),
                ],
              ),
            ),
          ),
        );
    if (!mounted || clinic == null) return;
    context.go(
      '/screens/$destination?clinicId=${Uri.encodeQueryComponent(clinic.id)}',
    );
  }

  Future<void> _openPlatformClinic(String preferredText) async {
    final state = context.read<PlatformBloc>().state;
    if (state.clinics.isEmpty) {
      _showStatus('La liste des cliniques est vide.', error: true);
      return;
    }
    final normalized = preferredText.toLowerCase();
    PlatformClinic? clinicByReference;
    for (final candidate in state.clinics) {
      final name = candidate.name.toLowerCase();
      if (candidate.id == preferredText ||
          normalized.contains(name) ||
          name.contains(normalized)) {
        clinicByReference = candidate;
        break;
      }
    }
    final clinic =
        clinicByReference ??
        await showDialog<PlatformClinic>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Choisir une clinique'),
            content: SizedBox(
              width: 380,
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final clinic in state.clinics)
                    ListTile(
                      title: Text(clinic.name),
                      subtitle: Text('${clinic.city} · ${clinic.status}'),
                      onTap: () => Navigator.pop(context, clinic),
                    ),
                ],
              ),
            ),
          ),
        );
    if (!mounted || clinic == null) return;
    context.go('/screens/sa3?clinicId=${Uri.encodeQueryComponent(clinic.id)}');
  }

  void _setStaffActive(List<String> values, {required bool isActive}) {
    final staffState = context.read<AdminBloc>().state;
    String? id = widget.userId;
    for (final member in staffState.staff) {
      if (values.contains(member.id) ||
          values.any(
            (value) => value.toLowerCase().contains(member.name.toLowerCase()),
          )) {
        id ??= member.id;
        break;
      }
    }
    if (id == null || id.isEmpty) {
      _showStatus('Sélectionnez un membre de l’équipe.', error: true);
      return;
    }
    context.read<AdminBloc>().add(
      AdminStaffStatusRequested(userId: id, isActive: isActive),
    );
  }

  Future<void> _chooseAdminDoctor() async {
    final clinicId = _activeClinicId;
    final doctors = context.read<AdminBloc>().state.doctors;
    if (clinicId == null || doctors.isEmpty) {
      _showStatus(
        'Aucun médecin n’est disponible dans cette clinique.',
        error: true,
      );
      return;
    }
    final doctor = await showDialog<AdminDoctorSchedule>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choisir un médecin'),
        content: SizedBox(
          width: 380,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final doctor in doctors)
                ListTile(
                  title: Text(doctor.fullName),
                  subtitle: Text(doctor.speciality),
                  onTap: () => Navigator.pop(context, doctor),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || doctor == null) return;
    context.go(
      '/screens/a6?clinicId=${Uri.encodeQueryComponent(clinicId)}'
      '&doctorId=${Uri.encodeQueryComponent(doctor.id)}',
    );
  }

  void _saveDoctorSchedule(List<String> values) {
    final clinicId = _activeClinicId;
    final adminState = context.read<AdminBloc>().state;
    final doctorId =
        widget.doctorId ??
        (adminState.doctors.isEmpty ? null : adminState.doctors.first.id);
    final fields = values.skip(1).toList(growable: false);
    if (clinicId == null || doctorId == null || fields.length < 13) {
      _showStatus(
        'Choisissez un médecin et vérifiez les heures du planning.',
        error: true,
      );
      return;
    }
    final dayNumbers = <String, int>{
      'Dim': 0,
      'Lun': 1,
      'Mar': 2,
      'Mer': 3,
      'Jeu': 4,
      'Ven': 5,
      'Sam': 6,
    };
    final days = fields.skip(6).take(5).toList(growable: false);
    final morningEnabled = fields[11] == 'true';
    final afternoonEnabled = fields[12] == 'true';
    final schedule = <AdminScheduleWindow>[];
    for (final day in days) {
      final weekday = dayNumbers[day];
      if (weekday == null) continue;
      if (morningEnabled && fields[0].isNotEmpty && fields[1].isNotEmpty) {
        schedule.add(
          AdminScheduleWindow(
            weekday: weekday,
            start: fields[0],
            end: fields[1],
          ),
        );
      }
      if (afternoonEnabled && fields[2].isNotEmpty && fields[3].isNotEmpty) {
        schedule.add(
          AdminScheduleWindow(
            weekday: weekday,
            start: fields[2],
            end: fields[3],
          ),
        );
      }
    }
    if (schedule.isEmpty) {
      _showStatus(
        'Activez au moins une vacation sur un jour de présence.',
        error: true,
      );
      return;
    }
    final slotMinutes = int.tryParse(fields[4]) ?? 20;
    context.read<AdminBloc>().add(
      AdminDoctorScheduleUpdateRequested(
        doctorId: doctorId,
        clinicId: clinicId,
        schedule: schedule,
        slotMinutes: slotMinutes,
      ),
    );
  }

  String? get _activeClinicId {
    if (widget.clinicId != null && widget.clinicId!.isNotEmpty) {
      return widget.clinicId;
    }
    final state = context.read<AuthBloc>().state;
    return state is Authenticated ? state.user.clinicId : null;
  }

  Future<void> _replaceSvgWithQr({
    required String selector,
    required String data,
    required String label,
    int size = 144,
  }) async {
    final controller = _controller;
    if (controller == null || data.isEmpty) return;
    final imageData = await QrPainter(
      data: data,
      version: QrVersions.auto,
      gapless: true,
    ).toImageData(256);
    if (imageData == null || !mounted) return;
    final png = base64Encode(
      imageData.buffer.asUint8List(
        imageData.offsetInBytes,
        imageData.lengthInBytes,
      ),
    );
    await controller.runJavaScript('''
      (() => {
        const svg = document.querySelector(${jsonEncode(selector)});
        if (!svg) return;
        const image = document.createElement('img');
        image.src = 'data:image/png;base64,$png';
        image.alt = ${jsonEncode(label)};
        image.setAttribute('aria-label', ${jsonEncode(label)});
        image.width = $size;
        image.height = $size;
        image.style.width = '${size}px';
        image.style.height = '${size}px';
        image.style.objectFit = 'contain';
        svg.replaceWith(image);
      })();
    ''');
  }

  void _syncReferenceData(Map<String, Object?> data) {
    final controller = _controller;
    if (controller == null) return;
    controller.runJavaScript('window.YirfoRenderData?.(${jsonEncode(data)});');
  }

  void _showStatus(String message, {required bool error}) {
    final controller = _controller;
    if (controller == null) return;
    final encoded = jsonEncode(message);
    final background = error ? '#FEE2E2' : '#CCFBF1';
    final foreground = error ? '#7F1D1D' : '#003733';
    controller.runJavaScript('''
      (() => {
        document.getElementById('yirfo-native-status')?.remove();
        const status = document.createElement('div');
        status.id = 'yirfo-native-status';
        status.setAttribute('role', 'status');
        status.textContent = $encoded;
        status.style.cssText = 'margin:12px 0;padding:12px 16px;border-radius:12px;background:$background;color:$foreground;font:500 14px/20px Inter,sans-serif';
        document.querySelector('main')?.prepend(status);
      })();
    ''');
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.broken_image_outlined, size: 40),
                const SizedBox(height: 12),
                const Text('Impossible de charger cet écran.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _loadReference,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return MultiBlocListener(
      listeners: [
        BlocListener<ClinicsBloc, ClinicsState>(
          listenWhen: (previous, current) =>
              current is ClinicByCodeLoaded ||
              current is ClinicByCodeFailure ||
              current is ClinicsLoaded &&
                  const {'p2', 'p13'}.contains(widget.screenId) ||
              current is ClinicsFailure &&
                  (previous is! ClinicsFailure ||
                      previous.message != current.message),
          listener: (context, state) {
            if (state is ClinicByCodeFailure) {
              _showStatus(state.message, error: true);
            } else if (state is ClinicByCodeLoaded) {
              context.go(
                '/screens/p3?clinicId=${Uri.encodeQueryComponent(state.clinic.id)}',
              );
            } else if (state is ClinicsLoaded &&
                const {'p2', 'p13'}.contains(widget.screenId)) {
              _syncReferenceData({
                'clinics': state.clinics
                    .map(
                      (clinic) => {
                        'id': clinic.id,
                        'name': clinic.name,
                        'city': clinic.city,
                        'address': clinic.address,
                        'queuePaused': clinic.queuePaused,
                      },
                    )
                    .toList(growable: false),
              });
            } else if (state is ClinicsFailure) {
              _showStatus(state.message, error: true);
            }
          },
        ),
        BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Authenticated) _syncAuthenticatedUser();
            if (state is Authenticated &&
                state.passwordChangeLoading &&
                state.actionMessage == null) {
              _showStatus(
                'Enregistrement du nouveau mot de passe…',
                error: false,
              );
            } else if (state is Authenticated && state.actionMessage != null) {
              _showStatus(state.actionMessage!, error: true);
            } else if (state is AuthUnauthenticated && state.message != null) {
              _showStatus(state.message!, error: true);
            } else if (state is PasswordResetSent) {
              _showStatus(
                'Si cette adresse est associée à un compte, un lien a été envoyé.',
                error: false,
              );
            } else if (state is PasswordResetCompleted) {
              _showStatus('Votre mot de passe a été mis à jour.', error: false);
            }
          },
        ),
        BlocListener<ClinicOnboardingBloc, ClinicOnboardingState>(
          listenWhen: (previous, current) =>
              previous.status != current.status &&
                  current.status == OnboardingStatus.success ||
              previous.status != current.status &&
                  current.status == OnboardingStatus.failure,
          listener: (context, state) {
            if (state.status == OnboardingStatus.failure) {
              _showStatus(
                state.error ?? 'Échec de l’inscription.',
                error: true,
              );
            } else if (state.clinic != null) {
              context.go(
                Uri(
                  path: '/screens/m2',
                  queryParameters: {
                    'clinicCode': state.clinic!.code,
                    'clinicName': state.clinic!.name,
                  },
                ).toString(),
              );
            }
          },
        ),
        BlocListener<PatientAppointmentsBloc, PatientAppointmentsState>(
          listenWhen: (previous, current) =>
              previous.clinic != current.clinic ||
              previous.doctors != current.doctors ||
              previous.slots != current.slots ||
              previous.slotsStatus != current.slotsStatus ||
              previous.selectedDate != current.selectedDate ||
              previous.appointments != current.appointments ||
              previous.appointmentsStatus != current.appointmentsStatus,
          listener: (context, state) {
            if (widget.screenId == 'p3') {
              _syncReferenceData({
                if (state.clinic case final clinic?)
                  'clinic': {
                    'id': clinic.id,
                    'name': clinic.name,
                    'city': clinic.city,
                    'address': clinic.address,
                    'queuePaused': clinic.queuePaused,
                  },
                'doctors': state.doctors
                    .map(
                      (doctor) => {
                        'id': doctor.id,
                        'fullName': doctor.fullName,
                        'speciality': doctor.speciality,
                        'slotMinutes': doctor.slotMinutes,
                      },
                    )
                    .toList(growable: false),
              });
            } else if (widget.screenId == 'p4') {
              if (state.slotsStatus == RequestStatus.failure) {
                _showStatus(
                  state.slotsError ?? 'Impossible de charger les créneaux.',
                  error: true,
                );
              }
              final doctor = state.doctors.where(
                (item) => item.id == widget.doctorId,
              );
              _syncReferenceData({
                if (doctor.isNotEmpty)
                  'doctor': {
                    'fullName': doctor.first.fullName,
                    'speciality': doctor.first.speciality,
                  },
                'slots': state.slots
                    .map(
                      (slot) => {
                        'startTime': slot.startTime,
                        'available': slot.available,
                      },
                    )
                    .toList(growable: false),
                'selectedDate': state.selectedDate,
                'slotsStatus': state.slotsStatus.name,
              });
            } else if (widget.screenId == 'p5') {
              final doctor = state.doctors.where(
                (item) => item.id == widget.doctorId,
              );
              _syncReferenceData({
                'selectedDate': widget.date,
                'startTime': widget.startTime,
                if (doctor.isNotEmpty)
                  'doctor': {
                    'fullName': doctor.first.fullName,
                    'speciality': doctor.first.speciality,
                  },
                if (state.clinic case final clinic?) 'clinicName': clinic.name,
              });
            } else if (const {
              'p1',
              'p6',
              'p13',
              'p14',
            }.contains(widget.screenId)) {
              final clinicsState = context.read<ClinicsBloc>().state;
              _syncReferenceData({
                'appointments': state.appointments
                    .map((appointment) {
                      final clinicName = clinicsState is ClinicsLoaded
                          ? clinicsState.clinics
                                .where(
                                  (clinic) => clinic.id == appointment.clinicId,
                                )
                                .firstOrNull
                                ?.name
                          : null;
                      return {
                        'id': appointment.id,
                        'clinicName': clinicName,
                        'doctorName': appointment.doctorName,
                        'date': appointment.date,
                        'startTime': appointment.startTime,
                        'status': appointment.status,
                      };
                    })
                    .toList(growable: false),
              });
            }
          },
        ),
        BlocListener<PatientAppointmentsBloc, PatientAppointmentsState>(
          listenWhen: (previous, current) =>
              (previous.bookingStatus != current.bookingStatus &&
              (current.bookingStatus == RequestStatus.success ||
                  current.bookingStatus == RequestStatus.failure)),
          listener: (context, state) {
            if (state.bookingStatus == RequestStatus.failure) {
              _showStatus(
                state.bookingError ?? 'Impossible de réserver ce créneau.',
                error: true,
              );
            } else if (state.bookingStatus == RequestStatus.success) {
              context.go('/screens/p6');
            }
          },
        ),
        BlocListener<PatientAppointmentsBloc, PatientAppointmentsState>(
          listenWhen: (previous, current) =>
              previous.cancellationStatus != current.cancellationStatus &&
              (current.cancellationStatus == RequestStatus.success ||
                  current.cancellationStatus == RequestStatus.failure),
          listener: (context, state) {
            if (state.cancellationStatus == RequestStatus.failure) {
              _showStatus(
                state.cancellationError ??
                    'Impossible d’annuler le rendez-vous.',
                error: true,
              );
            } else {
              context.go('/screens/p6');
            }
          },
        ),
        BlocListener<PatientAppointmentsBloc, PatientAppointmentsState>(
          listenWhen: (previous, current) =>
              previous.qrStatus != current.qrStatus &&
              (current.qrStatus == RequestStatus.success ||
                  current.qrStatus == RequestStatus.failure),
          listener: (context, state) {
            final qr = state.qr;
            if (state.qrStatus == RequestStatus.failure) {
              _showStatus(
                state.qrError ?? 'Impossible de créer le QR code.',
                error: true,
              );
            } else if (qr != null) {
              _replaceSvgWithQr(
                selector: 'main svg[aria-label*="QR"]',
                data: qr.token,
                label: 'QR code d’arrivée',
              );
            }
          },
        ),
        BlocListener<PatientTicketBloc, PatientTicketState>(
          listenWhen: (previous, current) =>
              previous.ticket != current.ticket ||
              previous.requestStatus != current.requestStatus,
          listener: (context, state) {
            final ticket = state.ticket;
            if (state.requestStatus == PatientTicketStatus.failure) {
              _showStatus(
                state.error ?? 'Impossible de charger le ticket.',
                error: true,
              );
            } else if (const {
                  'p9',
                  'p10',
                  'p11',
                  'p12',
                }.contains(widget.screenId) &&
                ticket != null) {
              final status = ticket.status.toUpperCase();
              final ticketPath = switch (widget.screenId) {
                'p9' when {'CALLED', 'IN_PROGRESS'}.contains(status) =>
                  '/screens/p10',
                'p9' when {'CANCELLED', 'CANCELED'}.contains(status) =>
                  '/screens/p8',
                'p10' when {'DONE', 'COMPLETED'}.contains(status) =>
                  '/screens/p11',
                _ => null,
              };
              if (ticketPath != null) {
                final clinicId = _activeClinicId;
                context.go(
                  '$ticketPath${clinicId == null ? '' : '?clinicId=${Uri.encodeQueryComponent(clinicId)}'}',
                );
                return;
              }
              _syncReferenceData({
                'ticket': {
                  'number': ticket.number,
                  'position': ticket.position,
                  'ahead': ticket.ahead,
                  'status': ticket.status,
                  'estimatedWaitMinutes': ticket.estimatedWaitMinutes,
                },
              });
            }
          },
        ),
        BlocListener<PatientTicketBloc, PatientTicketState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus &&
              (current.actionStatus == PatientTicketStatus.success ||
                  current.actionStatus == PatientTicketStatus.failure),
          listener: (context, state) {
            if (state.actionStatus == PatientTicketStatus.failure) {
              _showStatus(
                state.error ?? 'Impossible de modifier le ticket.',
                error: true,
              );
            } else if (state.actionStatus == PatientTicketStatus.success &&
                widget.screenId == 'p8' &&
                state.ticket != null) {
              final clinicId = state.ticket!.clinicId;
              final query = clinicId == null
                  ? ''
                  : '?clinicId=${Uri.encodeQueryComponent(clinicId)}';
              context.go('/screens/p9$query');
            } else if (state.actionStatus == PatientTicketStatus.success &&
                widget.screenId == 'p12') {
              context.go(
                '/screens/p8'
                '${_activeClinicId == null ? '' : '?clinicId=${Uri.encodeQueryComponent(_activeClinicId!)}'}',
              );
            } else {
              _showStatus(
                state.actionMessage ?? 'Votre ticket a été mis à jour.',
                error: false,
              );
            }
          },
        ),
        BlocListener<AdminBloc, AdminState>(
          listenWhen: (previous, current) =>
              previous.overview != current.overview ||
              previous.staff != current.staff ||
              previous.staffStatus != current.staffStatus ||
              previous.clinic != current.clinic ||
              previous.doctors != current.doctors ||
              previous.doctorsStatus != current.doctorsStatus ||
              previous.auditEntries != current.auditEntries,
          listener: (context, state) {
            if (const {'a2', 'a4'}.contains(widget.screenId) &&
                state.staffStatus == AdminRequestStatus.failure) {
              _showStatus(
                state.staffError ?? 'Impossible de charger les comptes.',
                error: true,
              );
            }
            if (widget.screenId == 'a6' &&
                state.doctorsStatus == AdminRequestStatus.failure) {
              _showStatus(
                state.doctorsError ?? 'Impossible de charger les plannings.',
                error: true,
              );
            }
            _syncReferenceData({
              'userId': widget.userId,
              if (state.overview case final overview?)
                'overview': {
                  'doctors': overview.doctors,
                  'staff': overview.staff,
                  'patientsToday': overview.patientsToday,
                  'clinicStatus': overview.clinicStatus,
                  'queuePaused': overview.queuePaused,
                },
              'staff': state.staff
                  .map(
                    (member) => {
                      'id': member.id,
                      'name': member.name,
                      'email': member.email,
                      'role': member.role,
                      'isActive': member.isActive,
                      'isOwner': member.isOwner,
                    },
                  )
                  .toList(growable: false),
              if (state.clinic case final clinic?)
                'clinic': {
                  'id': clinic.id,
                  'name': clinic.name,
                  'address': clinic.address,
                  'city': clinic.city,
                  'phone': clinic.phone,
                  'code': clinic.code,
                  'status': clinic.status,
                  'isListed': clinic.isListed,
                  'openingHours': clinic.openingHours
                      .map(
                        (hours) => {
                          'weekday': hours.weekday,
                          'open': hours.open,
                          'close': hours.close,
                        },
                      )
                      .toList(growable: false),
                },
              ..._adminDoctorsReferenceData(state),
              'auditEntries': state.auditEntries
                  .map(
                    (entry) => {
                      'id': entry.id,
                      'action': entry.action,
                      'at': entry.at?.toIso8601String(),
                      'actorName': entry.actorName,
                      'actorRole': entry.actorRole,
                    },
                  )
                  .toList(growable: false),
            });
          },
        ),
        BlocListener<PlatformBloc, PlatformState>(
          listenWhen: (previous, current) =>
              previous.overview != current.overview ||
              previous.clinics != current.clinics ||
              previous.clinic != current.clinic ||
              previous.auditEntries != current.auditEntries,
          listener: (context, state) {
            _syncReferenceData({
              if (state.overview case final overview?)
                'overview': {
                  'active': overview.active,
                  'pending': overview.pending,
                  'suspended': overview.suspended,
                  'total': overview.total,
                },
              'clinics': state.clinics
                  .map(
                    (clinic) => {
                      'id': clinic.id,
                      'name': clinic.name,
                      'city': clinic.city,
                      'address': clinic.address,
                      'status': clinic.status,
                      'code': clinic.code,
                    },
                  )
                  .toList(growable: false),
              if (state.clinic case final clinic?)
                'clinic': {
                  'id': clinic.id,
                  'name': clinic.name,
                  'city': clinic.city,
                  'address': clinic.address,
                  'status': clinic.status,
                  'statusReason': clinic.statusReason,
                  'ownerName': clinic.ownerName,
                  'ownerEmail': clinic.ownerEmail,
                },
              'auditEntries': state.auditEntries
                  .map(
                    (entry) => {
                      'action': entry.action,
                      'at': entry.at?.toIso8601String(),
                      'actor': entry.actor,
                    },
                  )
                  .toList(growable: false),
            });
          },
        ),
        BlocListener<PlatformBloc, PlatformState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus &&
              (current.actionStatus == PlatformRequestStatus.success ||
                  current.actionStatus == PlatformRequestStatus.failure),
          listener: (context, state) {
            if (state.actionStatus == PlatformRequestStatus.failure) {
              _showStatus(state.error ?? 'Action impossible.', error: true);
              return;
            }
            final creation = state.creation;
            final password = creation?.temporaryPassword;
            if (widget.screenId == 'sa4' && creation != null) {
              _syncReferenceData({
                'createdClinic': {
                  'name': creation.clinic.name,
                  'code': creation.clinic.code,
                  'adminName': creation.clinic.ownerName,
                  'adminEmail': creation.clinic.ownerEmail,
                  'temporaryPassword': creation.temporaryPassword,
                },
              });
            }
            _showStatus(
              password == null || password.isEmpty
                  ? state.actionMessage ?? 'Action terminée.'
                  : widget.screenId == 'sa4'
                  ? 'Clinique créée. Le mot de passe temporaire est affiché une seule fois.'
                  : 'Clinique créée. Copiez le mot de passe temporaire affiché.',
              error: false,
            );
            if (password != null && password.isNotEmpty) {
              context.read<PlatformBloc>().add(
                const PlatformCreationResultConsumed(),
              );
            }
          },
        ),
        BlocListener<AdminBloc, AdminState>(
          listenWhen: (previous, current) =>
              (previous.clinicStatus != current.clinicStatus &&
                  current.clinicStatus == AdminRequestStatus.failure) ||
              (previous.doctorsStatus != current.doctorsStatus &&
                  current.doctorsStatus == AdminRequestStatus.failure) ||
              (previous.auditStatus != current.auditStatus &&
                  current.auditStatus == AdminRequestStatus.failure),
          listener: (context, state) => _showStatus(
            state.clinicError ??
                state.doctorsError ??
                state.auditError ??
                'Impossible de charger les données.',
            error: true,
          ),
        ),
        BlocListener<AdminBloc, AdminState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus &&
              (current.actionStatus == AdminRequestStatus.success ||
                  current.actionStatus == AdminRequestStatus.failure),
          listener: (context, state) {
            final account = state.createdAccount;
            final password = account?.temporaryPassword;
            if (widget.screenId == 'a3' && account != null) {
              _syncReferenceData({
                'createdAccount': {
                  'name': account.user.name,
                  'role': account.user.role,
                  'temporaryPassword': account.temporaryPassword,
                },
              });
            }
            _showStatus(
              state.actionStatus == AdminRequestStatus.failure
                  ? state.actionError ?? 'Action impossible.'
                  : password == null || widget.screenId == 'a3'
                  ? state.actionMessage ?? 'Action terminée.'
                  : 'Compte créé. Copiez le mot de passe temporaire affiché.',
              error: state.actionStatus == AdminRequestStatus.failure,
            );
          },
        ),
        BlocListener<DoctorBloc, DoctorState>(
          listenWhen: (previous, current) =>
              previous.day != current.day ||
              previous.history != current.history ||
              previous.todayStatus != current.todayStatus ||
              previous.historyStatus != current.historyStatus,
          listener: (context, state) {
            final day = state.day;
            final history = state.history;
            if (const {'d1', 'd2', 'd3', 'd4'}.contains(widget.screenId) &&
                state.todayStatus == DoctorRequestStatus.failure) {
              _showStatus(
                state.error ?? 'Impossible de charger la journée.',
                error: true,
              );
            }
            _syncReferenceData({
              'selectedItemId': widget.itemId,
              'selectedItemType': widget.itemType,
              if (day case final value?)
                'day': {
                  'toSee': value.summary.toSee,
                  'seen': value.summary.seen,
                  'absent': value.summary.absent,
                  'items': value.items
                      .map(
                        (item) => {
                          'id': item.id,
                          'type': item.type,
                          'patientName': item.patientName,
                          'source': item.source,
                          'status': item.status,
                          'time': item.time,
                          'number': item.number,
                        },
                      )
                      .toList(growable: false),
                },
              if (history case final value?)
                'history': {
                  'items': value.items
                      .map(
                        (item) => {
                          'patientName': item.patientName,
                          'type': item.type,
                          'status': item.status,
                          'time': item.time,
                          'number': item.number,
                          'date': item.date,
                        },
                      )
                      .toList(growable: false),
                  'summary': {
                    'seen': value.summary.seen,
                    'noShows': value.summary.noShows,
                    'days': value.summary.days,
                    'averagePerDay': value.summary.averagePerDay,
                  },
                },
            });
          },
        ),
        BlocListener<ReceptionBloc, ReceptionState>(
          listenWhen: (previous, current) =>
              previous.queue != current.queue ||
              previous.arrivals != current.arrivals,
          listener: (context, state) {
            final queue = state.queue;
            _syncReferenceData({
              if (queue case final value?)
                'queue': {
                  'waitingCount': value.stats.waiting,
                  'inProgress': value.stats.inProgress,
                  'doneToday': value.stats.doneToday,
                  'longestWaitingMinutes': value.stats.longestWaitingMinutes,
                  'avgConsultationMinutes': value.stats.avgConsultationMinutes,
                  'queuePaused': value.stats.queuePaused,
                  'called': value.called
                      .map(
                        (entry) => {
                          'id': entry.id,
                          'number': entry.number,
                          'displayNumber': entry.displayNumber,
                          'status': entry.status,
                          'source': entry.source,
                          'patientName': entry.patientName,
                          'waitingMinutes': entry.waitingMinutes,
                          'doctorName': entry.doctorName,
                        },
                      )
                      .toList(growable: false),
                  'waiting': value.waiting
                      .map(
                        (entry) => {
                          'id': entry.id,
                          'number': entry.number,
                          'displayNumber': entry.displayNumber,
                          'status': entry.status,
                          'source': entry.source,
                          'patientName': entry.patientName,
                          'waitingMinutes': entry.waitingMinutes,
                          'doctorName': entry.doctorName,
                        },
                      )
                      .toList(growable: false),
                },
              'arrivals': state.arrivals
                  .map(
                    (arrival) => {
                      'id': arrival.id,
                      'date': arrival.date,
                      'startTime': arrival.startTime,
                      'endTime': arrival.endTime,
                      'status': arrival.status,
                      'patientName': arrival.patientName,
                      'checkedIn': arrival.checkedIn,
                      'doctorName': arrival.doctorName,
                    },
                  )
                  .toList(growable: false),
            });
          },
        ),
        BlocListener<ReceptionBloc, ReceptionState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus &&
              (current.actionStatus == ReceptionRequestStatus.success ||
                  current.actionStatus == ReceptionRequestStatus.failure),
          listener: (context, state) => _showStatus(
            state.actionStatus == ReceptionRequestStatus.failure
                ? state.actionError ?? 'Action impossible.'
                : state.actionMessage ?? 'Action terminée.',
            error: state.actionStatus == ReceptionRequestStatus.failure,
          ),
        ),
        BlocListener<DoctorBloc, DoctorState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus &&
                  (current.actionStatus == DoctorRequestStatus.success ||
                      current.actionStatus == DoctorRequestStatus.failure) ||
              previous.undoStatus != current.undoStatus &&
                  (current.undoStatus == DoctorRequestStatus.success ||
                      current.undoStatus == DoctorRequestStatus.failure),
          listener: (context, state) {
            final failed =
                state.actionStatus == DoctorRequestStatus.failure ||
                state.undoStatus == DoctorRequestStatus.failure;
            _showStatus(
              failed
                  ? state.actionError ?? state.undoError ?? 'Action impossible.'
                  : state.undoStatus == DoctorRequestStatus.success
                  ? 'La dernière action a été annulée.'
                  : 'Les patients sélectionnés ont été mis à jour.',
              error: failed,
            );
          },
        ),
      ],
      child: WebViewWidget(controller: controller),
    );
  }
}

String _interactionScript(
  String screenId,
  String? resetToken,
  String? clinicCode,
  String? clinicName,
) {
  final targets = jsonEncode({
    ...?_navigationTargets[screenId],
    ...?_sharedNavigationTargets[_navigationGroup(screenId)],
  });
  final formFallback = switch (screenId) {
    '2' => '/login?functional=true',
    '3' => '/register?functional=true',
    '4' => '/forgot-password?functional=true',
    '5' =>
      '/reset-password?functional=true&token=${Uri.encodeQueryComponent(resetToken ?? '')}',
    '6' => '/change-password?functional=true',
    _ => _screenSubmitRoutes[screenId],
  };
  final submitFallback = jsonEncode(formFallback);
  final encodedId = jsonEncode(screenId);
  final encodedClinicCode = jsonEncode(clinicCode);
  final encodedClinicName = jsonEncode(clinicName);

  return '''
    <script>
      (() => {
        const screenId = $encodedId;
        const clinicCode = $encodedClinicCode;
        const clinicName = $encodedClinicName;
        if (screenId === 'm2') {
          if (clinicCode) {
            const code = document.querySelector(
              'main p[data-design-text-token="display-lg-mobile"]'
            );
            if (code) code.textContent = clinicCode;
            document.querySelectorAll('main [aria-label]').forEach((node) => {
              const label = node.getAttribute('aria-label') || '';
              if (label.includes('QR Code')) {
                node.setAttribute('aria-label', 'QR Code ' + clinicCode);
              }
            });
          }
          if (clinicName) {
            const name = Array.from(document.querySelectorAll('main p'))
              .find((node) => node.textContent.trim() === 'Clinique Espoir');
            if (name) name.textContent = clinicName;
          }
        }
        if (screenId === 'm3' && clinicName) {
          const pendingName = document.querySelector('#view-pending h1');
          const suspendedName = document.querySelector('#view-suspended p');
          if (pendingName) pendingName.textContent = clinicName;
          if (suspendedName) suspendedName.textContent = clinicName;
        }
        window.YirfoRenderData = (data) => {
          if (Array.isArray(data.clinics)) window.yirfoClinics = data.clinics;
          if (data.user && ['a8', 'd6', 'p15', 'sa6'].includes(screenId)) {
            const main = document.querySelector('main');
            const name = screenId === 'p15'
              ? main && main.querySelector('h1')
              : main && main.querySelector('h2');
            const email = main && Array.from(main.querySelectorAll('p'))
              .find((node) => node.textContent.includes('@'));
            let displayName = data.user.name || '';
            if (screenId === 'd6' && !displayName.toLowerCase().startsWith('dr.')) {
              displayName = 'Dr. ' + displayName;
            }
            if (name) name.textContent = displayName;
            if (email) email.textContent = data.user.email || '';
          }
          if (screenId === 'a3' && data.createdAccount) {
            const form = document.getElementById('create-form-section');
            const result = document.getElementById('temp-pwd-section');
            const summary = document.getElementById('created-account-summary');
            const password = document.getElementById('generated-pwd-text');
            if (form) form.classList.add('hidden');
            if (result) result.classList.remove('hidden');
            if (summary) summary.textContent = [
              data.createdAccount.name,
              data.createdAccount.speciality || data.createdAccount.role
            ].filter(Boolean).join(' · ');
            if (password) {
              password.textContent = data.createdAccount.temporaryPassword || '';
            }
          }
          if (screenId === 'sa4' && data.createdClinic) {
            const form = document.getElementById('create-form-view');
            const result = document.getElementById('create-result-view');
            const password = result && result.querySelector('.tracking-wider');
            if (form) form.classList.add('hidden');
            if (result) result.classList.remove('hidden');
            if (password) {
              password.textContent = data.createdClinic.temporaryPassword || '';
            }
          }
          if (Array.isArray(data.appointments)) {
            window.yirfoAppointments = data.appointments;
          }
          if (screenId === 'p1' && Array.isArray(window.yirfoAppointments)) {
            const today = new Date().toISOString().slice(0, 10);
            const appointment = window.yirfoAppointments
              .filter((item) => item.status === 'BOOKED' && item.date >= today)
              .sort((a, b) =>
                (a.date + a.startTime).localeCompare(b.date + b.startTime)
              )[0];
            const card = document.querySelector('[data-component-id="card-no-ticket"]');
            if (appointment && card) {
              const title = card.querySelector('h1');
              const description = card.querySelector('p');
              const action = card.querySelector('button[data-component-id="button-primary"]');
              const date = new Intl.DateTimeFormat('fr-FR', {
                weekday: 'long', day: 'numeric', month: 'short', year: 'numeric'
              }).format(new Date(appointment.date + 'T12:00:00'));
              if (title) title.textContent = 'Votre prochain rendez-vous';
              if (description) description.textContent =
                [appointment.doctorName, date, appointment.startTime]
                  .filter(Boolean).join(' · ');
              if (action) {
                action.dataset.appointmentId = appointment.id || '';
                const label = action.querySelector(
                  '[data-design-text-token="label-lg"]'
                );
                if (label) label.textContent = 'Voir mon rendez-vous';
              }
            }
          }
          if (screenId === 'p13' && Array.isArray(window.yirfoAppointments)) {
            const container = document.getElementById('hist-list');
            const empty = document.getElementById('hist-empty');
            const template = container && container.querySelector('article');
            if (container && template) {
              const cardTemplate = template.cloneNode(true);
              container.querySelectorAll('article').forEach((node) => node.remove());
              const history = window.yirfoAppointments
                .filter((appointment) =>
                  ['COMPLETED', 'DONE', 'NO_SHOW', 'CANCELLED']
                    .includes((appointment.status || '').toUpperCase())
                )
                .sort((a, b) => (b.date || '').localeCompare(a.date || ''));
              history.forEach((appointment) => {
                const card = cardTemplate.cloneNode(true);
                const clinic = (window.yirfoClinics || [])
                  .find((item) => item.id === appointment.clinicId);
                const title = card.querySelector('h2');
                const detail = card.querySelector('p');
                const badge = card.querySelector('span.rounded-full');
                const status = (appointment.status || '').toUpperCase();
                const date = appointment.date
                  ? new Intl.DateTimeFormat('fr-FR', {
                      day: 'numeric', month: 'short', year: 'numeric'
                    }).format(new Date(appointment.date + 'T12:00:00'))
                  : '';
                if (title) title.textContent =
                  clinic && clinic.name || 'Clinique';
                if (detail) detail.textContent =
                  [appointment.doctorName, date, appointment.startTime]
                    .filter(Boolean).join(' · ');
                if (badge) {
                  badge.textContent = status === 'NO_SHOW'
                    ? 'Absent' : status === 'CANCELLED'
                      ? 'Annulé' : 'Terminé';
                }
                container.appendChild(card);
              });
              if (empty) empty.classList.toggle('hidden', history.length !== 0);
            }
          }
          if (screenId === 'd5' && data.history) {
            const history = data.history;
            const section = document.querySelector(
              'section[aria-label="Consultations par jour"]'
            );
            const empty = document.getElementById('hist-empty');
            const seen = document.getElementById('stat-seen');
            const absent = document.getElementById('stat-absent');
            const average = document.getElementById('stat-avg');
            if (seen) seen.textContent = history.summary.seen || 0;
            if (absent) absent.textContent = history.summary.noShows || 0;
            if (average) {
              average.textContent = Number(history.summary.averagePerDay || 0)
                .toLocaleString('fr-FR', {maximumFractionDigits: 1});
            }
            const groupTemplate = section &&
              section.querySelector(':scope > div.rounded-lg');
            if (section && groupTemplate) {
              const rowTemplate = groupTemplate.querySelector('[id^="day-"]')
                ?.firstElementChild;
              if (rowTemplate) {
                const groups = new Map();
                (history.items || []).forEach((item) => {
                  const day = item.date || '';
                  if (!groups.has(day)) groups.set(day, []);
                  groups.get(day).push(item);
                });
                section.querySelectorAll(':scope > div.rounded-lg')
                  .forEach((node) => node.remove());
                Array.from(groups.entries())
                  .sort(([a], [b]) => b.localeCompare(a))
                  .forEach(([day, items], index) => {
                    const group = groupTemplate.cloneNode(true);
                    const button = group.querySelector('button');
                    const content = group.querySelector('[id^="day-"]');
                    const heading = button &&
                      button.querySelector('[data-design-text-token="title-md"]');
                    if (heading && day) {
                      heading.textContent = new Intl.DateTimeFormat('fr-FR', {
                        weekday: 'long', day: 'numeric', month: 'short', year: 'numeric'
                      }).format(new Date(day + 'T12:00:00'));
                    }
                    if (content) {
                      content.id = 'doctor-history-' + index;
                      content.classList.toggle('hidden', index !== 0);
                      content.querySelectorAll(':scope > div')
                        .forEach((node) => node.remove());
                      items.forEach((item) => {
                        const row = rowTemplate.cloneNode(true);
                        const labels = row.querySelectorAll('p');
                        if (labels[0]) labels[0].textContent = item.patientName || '';
                        if (labels[1]) labels[1].textContent =
                          item.time || (item.number ? 'File n° ' + item.number : '');
                        const badge = row.querySelector('span.rounded-full');
                        const statusLabel = badge &&
                          badge.querySelector('span:last-child');
                        const isAbsent = ['ABSENT', 'NO_SHOW']
                          .includes((item.status || '').toUpperCase());
                        if (statusLabel) statusLabel.textContent =
                          isAbsent ? 'Absent' : 'Réalisé';
                        if (badge) badge.className =
                          'px-2.5 py-1 rounded-full font-label text-label-sm inline-flex items-center gap-1 ' +
                          (isAbsent
                            ? 'bg-light-status-cancelled-container text-light-on-status-cancelled-container'
                            : 'bg-light-status-done-container text-light-on-status-done-container');
                        content.appendChild(row);
                      });
                    }
                    if (button && content) {
                      button.removeAttribute('onclick');
                      button.addEventListener('click', () =>
                        content.classList.toggle('hidden')
                      );
                    }
                    section.appendChild(group);
                  });
                if (empty) empty.classList.toggle(
                  'hidden', (history.items || []).length !== 0
                );
              }
            }
          }
          if (screenId === 'sa1' && data.overview) {
            const values = document.querySelectorAll(
              'main [data-design-text-token="display-lg-mobile"]'
            );
            if (values[0]) values[0].textContent = data.overview.active || 0;
            if (values[1]) values[1].textContent = data.overview.pending || 0;
            if (values[2]) values[2].textContent = data.overview.suspended || 0;
          }
          if (screenId === 'a1' && data.overview) {
            const cards = document.querySelectorAll(
              'main [aria-label="Indicateurs de la clinique"] ' +
              '[data-design-text-token="display-lg-mobile"]'
            );
            const receptionists = (data.staff || []).filter(
              (member) => member.role === 'RECEPTIONIST'
            ).length;
            if (cards[0]) cards[0].textContent = receptionists;
            if (cards[1]) cards[1].textContent = data.overview.doctors || 0;
            if (cards[2]) cards[2].textContent =
              (data.overview.patientsToday || 0).toLocaleString('fr-FR');
          }
          if (screenId === 'p2' && Array.isArray(data.clinics)) {
            const host = document.getElementById('st-content');
            const template = host && host.querySelector('a[href="#detail"]');
            if (host && template) {
              const cardTemplate = template.cloneNode(true);
              host.querySelectorAll(':scope > a[href="#detail"]')
                .forEach((node) => node.remove());
              const loader = host.querySelector(':scope > .py-2');
              data.clinics.forEach((clinic) => {
                const card = cardTemplate.cloneNode(true);
                if (clinic.id) card.dataset.clinicId = clinic.id;
                const title = card.querySelector('h2');
                const description = card.querySelector('p');
                const status = card.querySelector('span.shrink-0');
                if (title) title.textContent = clinic.name || '';
                if (description) {
                  description.textContent = [clinic.city, clinic.address]
                    .filter(Boolean).join(' · ');
                }
                if (status) {
                  status.textContent = clinic.queuePaused ? 'File en pause' : 'Ouvert';
                }
                if (loader) host.insertBefore(card, loader);
                else host.appendChild(card);
              });
            }
          }
          if (screenId === 'p3') {
            const main = document.querySelector('main');
            const clinic = data.clinic;
            const title = main && main.querySelector('section h2');
            if (clinic && title) title.textContent = clinic.name || '';
            const doctorSection = main && Array.from(main.querySelectorAll('section'))
              .find((section) => {
                const heading = section.querySelector('h2');
                return heading && heading.textContent.includes('Choisir un médecin');
              });
            const template = doctorSection &&
              doctorSection.querySelector('a[href="#slots"]');
            if (doctorSection && template && Array.isArray(data.doctors)) {
              const cardTemplate = template.cloneNode(true);
              doctorSection.querySelectorAll('a[href="#slots"]')
                .forEach((node) => node.remove());
              data.doctors.forEach((doctor) => {
                const card = cardTemplate.cloneNode(true);
                const name = card.querySelector('h3');
                const details = card.querySelector('p');
                if (name) name.textContent = doctor.fullName || '';
                if (details) details.textContent = doctor.speciality || '';
                if (doctor.id) card.dataset.doctorId = doctor.id;
                doctorSection.appendChild(card);
              });
            }
          }
          if (screenId === 'p4') {
            const doctorName = document.getElementById('slot-doc-name');
            const doctorSpec = document.getElementById('slot-doc-spec');
            if (data.doctor && doctorName) doctorName.textContent = data.doctor.fullName || '';
            if (data.doctor && doctorSpec) doctorSpec.textContent = data.doctor.speciality || '';
            const selectedDate = data.selectedDate ||
              window.yirfoSelectedCalendarDate;
            if (selectedDate) {
              window.yirfoSelectedCalendarDate = selectedDate;
              const selected = new Date(selectedDate + 'T12:00:00');
              window.yirfoCalendarMonth = new Date(
                selected.getFullYear(), selected.getMonth(), 1
              );
              window.yirfoRenderAppointmentCalendar = (month) => {
                const days = document.getElementById('calendar-days');
                const heading = days && days.parentElement.querySelector('h2');
                if (!days || !heading) return;
                const year = month.getFullYear();
                const monthIndex = month.getMonth();
                const monthTitle = new Intl.DateTimeFormat('fr-FR', {
                  month: 'long', year: 'numeric'
                }).format(month);
                heading.textContent = monthTitle.charAt(0).toUpperCase() +
                  monthTitle.slice(1);
                days.replaceChildren();
                const offset = (new Date(year, monthIndex, 1).getDay() + 6) % 7;
                for (let index = 0; index < offset; index++) {
                  const blank = document.createElement('span');
                  blank.className = 'w-10 h-10';
                  days.appendChild(blank);
                }
                const dayCount = new Date(year, monthIndex + 1, 0).getDate();
                for (let day = 1; day <= dayCount; day++) {
                  const date = new Date(year, monthIndex, day, 12);
                  const today = new Date();
                  today.setHours(12, 0, 0, 0);
                  const isPast = date < today;
                  const dateKey = [
                    year, String(monthIndex + 1).padStart(2, '0'),
                    String(day).padStart(2, '0')
                  ].join('-');
                  const active = dateKey === window.yirfoSelectedCalendarDate;
                  const button = document.createElement('button');
                  button.type = 'button';
                  button.dataset.date = dateKey;
                  button.setAttribute('aria-label',
                    new Intl.DateTimeFormat('fr-FR', {
                      weekday: 'long', day: 'numeric', month: 'long', year: 'numeric'
                    }).format(date));
                  button.className = active
                    ? 'cal-day w-10 h-10 rounded-full bg-light-primary text-light-on-primary shadow-sm flex flex-col items-center justify-center gap-0.5 font-title text-label-md tabular-nums'
                    : 'cal-day w-10 h-10 rounded-full text-light-on-surface hover:bg-light-surface-container flex flex-col items-center justify-center gap-0.5 font-label text-label-md tabular-nums';
                  if (isPast && !active) {
                    button.disabled = true;
                    button.className =
                      'cal-day w-10 h-10 rounded-full text-light-on-surface-variant/80 flex items-center justify-center font-label text-label-md tabular-nums cursor-not-allowed';
                  }
                  button.innerHTML = '<span>' + day + '</span>' +
                    (active ? '<span class="w-1.5 h-1.5 rounded-full bg-light-on-primary"></span>' : '');
                  if (active) button.setAttribute('aria-current', 'date');
                  button.addEventListener('click', () => {
                    const shortLabel = new Intl.DateTimeFormat('fr-FR', {
                      weekday: 'short', day: 'numeric', month: 'short'
                    }).format(date);
                    const fullLabel = new Intl.DateTimeFormat('fr-FR', {
                      weekday: 'long', day: 'numeric', month: 'short', year: 'numeric'
                    }).format(date);
                    if (window.selectDay) {
                      window.selectDay(dateKey, shortLabel, fullLabel);
                    }
                  });
                  days.appendChild(button);
                }
              };
              window.yirfoRenderAppointmentCalendar(
                window.yirfoCalendarMonth
              );
              const calendar = document.querySelector(
                'section[aria-label="Calendrier des rendez-vous"]'
              );
              if (calendar && !calendar.dataset.monthNavigationBound) {
                calendar.dataset.monthNavigationBound = 'true';
                calendar.querySelectorAll('button[aria-label^="Mois "]')
                  .forEach((button) => button.addEventListener('click', () => {
                    const direction = button.getAttribute('aria-label') ===
                      'Mois suivant' ? 1 : -1;
                    const month = window.yirfoCalendarMonth || selected;
                    window.yirfoCalendarMonth = new Date(
                      month.getFullYear(), month.getMonth() + direction, 1
                    );
                    window.yirfoRenderAppointmentCalendar(
                      window.yirfoCalendarMonth
                    );
                  }));
              }
            }
            window.yirfoSlotAvailabilityReady =
              data.slotsStatus === 'success';
            window.yirfoAvailableSlotTimes = window.yirfoSlotAvailabilityReady
              ? (data.slots || []).filter((slot) => slot.available)
                .map((slot) => slot.startTime)
              : [];
            window.pAllowedHours = Array.from(new Set(
              window.yirfoAvailableSlotTimes.map((slot) =>
                Number(String(slot).slice(0, 2))
              )
            )).sort((left, right) => left - right);
            if (window.renderPatientClock &&
                !window.yirfoRenderPatientClockWrapped) {
              window.yirfoRenderPatientClockWrapped = true;
              const renderPatientClock = window.renderPatientClock;
              window.renderPatientClock = () => {
                renderPatientClock();
                const times = window.yirfoAvailableSlotTimes || [];
                const hour = String(window.pHour24).padStart(2, '0');
                document.querySelectorAll('#p-clock-numbers button')
                  .forEach((button) => {
                    const text = button.textContent.trim();
                    const available = window.yirfoSlotAvailabilityReady &&
                      (window.pClockMode === 'hour'
                        ? times.some((time) => time.startsWith(text.slice(0, 2) + ':'))
                        : times.includes(hour + ':' + text));
                    button.disabled = !available;
                    button.classList.toggle('opacity-40', !available);
                    button.classList.toggle('cursor-not-allowed', !available);
                  });
                const selectedTime = hour + ':' +
                  String(window.pMinute).padStart(2, '0');
                const confirm = document.querySelector(
                  'button[onclick="confirmPatientClock()"]'
                );
                if (confirm) {
                  confirm.disabled = !window.yirfoSlotAvailabilityReady ||
                    !times.includes(selectedTime);
                  confirm.classList.toggle('opacity-50', confirm.disabled);
                  confirm.classList.toggle('cursor-not-allowed', confirm.disabled);
                }
              };
            }
            if (data.selectedDate) {
              const date = new Date(data.selectedDate + 'T12:00:00');
              const fullDate = new Intl.DateTimeFormat('fr-FR', {
                weekday: 'long', day: 'numeric', month: 'short', year: 'numeric'
              }).format(date);
              const dateLabel = document.getElementById('selected-date-label');
              const clockTitle = document.getElementById('p-clock-title');
              if (dateLabel) dateLabel.textContent = fullDate;
              if (clockTitle) clockTitle.textContent = fullDate;
              window.currentShortDate = new Intl.DateTimeFormat('fr-FR', {
                weekday: 'short', day: 'numeric', month: 'short'
              }).format(date);
            }
            const selected = window.yirfoSlotAvailabilityReady
              ? (data.slots || []).find((slot) => slot.available)
              : null;
            const currentTime = window.currentTime;
            const time = selected &&
              (window.yirfoAvailableSlotTimes.includes(currentTime)
                ? currentTime : selected.startTime);
            const timeLabel = document.getElementById('selected-time-label');
            const cta = document.getElementById('cta-slot-label');
            if (time && timeLabel) timeLabel.textContent = time;
            if (time && cta) cta.textContent =
              'Réserver · ' + (window.currentShortDate || '') + ' à ' + time;
            if (time) window.currentTime = time;
            else {
              if (timeLabel) timeLabel.textContent =
                window.yirfoSlotAvailabilityReady ? '—' : '…';
              if (cta) cta.textContent = window.yirfoSlotAvailabilityReady
                ? 'Aucun créneau disponible' : 'Chargement des créneaux…';
              window.currentTime = '';
            }
            const reserve = document.querySelector('footer button');
            if (reserve) {
              reserve.disabled = !window.yirfoSlotAvailabilityReady ||
                !window.yirfoAvailableSlotTimes.includes(
                  window.currentTime
                );
              reserve.classList.toggle('opacity-50', reserve.disabled);
              reserve.classList.toggle('cursor-not-allowed', reserve.disabled);
            }
            const clockModal = document.getElementById('p-clock-modal');
            if (clockModal && !clockModal.classList.contains('hidden') &&
                window.renderPatientClock) {
              window.renderPatientClock();
            }
          }
          if (screenId === 'p5') {
            const summary = document.querySelector('main .rounded-md');
            if (summary) {
              const lines = summary.children;
              if (data.clinicName && lines[0]) lines[0].textContent = data.clinicName;
              if (data.doctor && lines[1]) {
                lines[1].textContent = data.doctor.fullName + ' · ' +
                  (data.doctor.speciality || '');
              }
              if (data.selectedDate && lines[2]) {
                const date = new Date(data.selectedDate + 'T12:00:00');
                const fullDate = new Intl.DateTimeFormat('fr-FR', {
                  weekday: 'long', day: 'numeric', month: 'short', year: 'numeric'
                }).format(date);
                lines[2].textContent = fullDate + ' · ' + (data.startTime || '');
              }
            }
          }
          if (screenId === 'p14' && Array.isArray(data.appointments)) {
            const main = document.querySelector('main');
            const template = main && main.querySelector('article');
            if (main && template) {
              const cardTemplate = template.cloneNode(true);
              main.querySelectorAll('article').forEach((node) => node.remove());
              const upcoming = data.appointments
                .filter((appointment) =>
                  !['DONE', 'COMPLETED', 'CANCELLED', 'ABSENT', 'NO_SHOW']
                    .includes((appointment.status || '').toUpperCase())
                )
                .sort((left, right) =>
                  (left.date + left.startTime).localeCompare(
                    right.date + right.startTime
                  )
                );
              upcoming.forEach((appointment) => {
                const card = cardTemplate.cloneNode(true);
                const title = card.querySelector('h2');
                const time = card.querySelector('h2 + span');
                const details = card.querySelector('p');
                const date = appointment.date
                  ? new Intl.DateTimeFormat('fr-FR', {
                      weekday: 'long', day: 'numeric', month: 'short'
                    }).format(new Date(appointment.date + 'T12:00:00'))
                  : '';
                if (title) title.textContent = 'Rendez-vous à venir';
                if (time) time.textContent = appointment.startTime || '';
                if (details) details.textContent = [
                  appointment.doctorName,
                  date,
                  appointment.startTime,
                  appointment.clinicName
                ].filter(Boolean).join(' · ');
                card.tabIndex = 0;
                card.setAttribute('role', 'link');
                card.addEventListener('click', () => navigate('/screens/p6'));
                main.appendChild(card);
              });
              if (upcoming.length === 0) {
                const empty = document.createElement('p');
                empty.className =
                  'rounded-lg bg-light-surface-container-lowest p-4 text-light-on-surface-variant font-body text-body-md';
                empty.textContent = 'Aucun rendez-vous à venir.';
                main.appendChild(empty);
              }
            }
          }
          if (screenId === 'p6' && Array.isArray(data.appointments)) {
            const upcoming = document.getElementById('rdv-upcoming');
            const past = document.getElementById('rdv-past');
            const renderList = (container, items, isPast) => {
              const template = container && container.querySelector('article');
              if (!container || !template) return;
              const cardTemplate = template.cloneNode(true);
              container.querySelectorAll('article').forEach((node) => node.remove());
              items.forEach((appointment) => {
                const card = cardTemplate.cloneNode(true);
                const name = card.querySelector('h2');
                const details = card.querySelector('p[data-design-text-token="body-md"]');
                const date = card.querySelector('p[data-design-text-token="label-md"] span:last-child');
                if (name) name.textContent = appointment.doctorName || 'Médecin';
                if (details) details.textContent = appointment.status || '';
                if (date) date.textContent = (appointment.date || '') + ' · ' + (appointment.startTime || '');
                const qrLink = card.querySelector('a[href="#detail"]');
                if (qrLink && appointment.id) qrLink.dataset.appointmentId = appointment.id;
                const cancel = card.querySelector('button');
                if (cancel && appointment.id) cancel.dataset.appointmentId = appointment.id;
                if (isPast) card.querySelector('a[href="#detail"]')?.remove();
                container.appendChild(card);
              });
            };
            const isPastStatus = (appointment) =>
              ['DONE', 'COMPLETED', 'CANCELLED', 'ABSENT', 'NO_SHOW']
                .includes(appointment.status);
            renderList(upcoming, data.appointments.filter((item) => !isPastStatus(item)), false);
            renderList(past, data.appointments.filter(isPastStatus), true);
          }
          if (['p9', 'p10', 'p11', 'p12'].includes(screenId) && data.ticket) {
            const ticket = data.ticket;
            const main = document.querySelector('main');
            const heading = screenId === 'p9' && main && main.querySelector('h1');
            const metric = main && main.querySelector('[data-design-text-token="display-lg"]');
            const wait = main && Array.from(main.querySelectorAll('p'))
              .find((node) => node.textContent.includes('attente'));
            if (heading) heading.textContent = 'Ticket n° ' + ticket.number;
            if (metric) metric.textContent = ticket.position + 'e';
            if (wait) wait.textContent = '≈ ' + ticket.estimatedWaitMinutes + ' min d’attente';
            const clinic = main && main.querySelector('article p');
            if (clinic && ticket.clinicName) clinic.textContent = ticket.clinicName;
            if (main && screenId !== 'p9') {
              main.querySelectorAll('span, p').forEach((node) => {
                if (node.textContent.toLowerCase().includes('ticket n°')) {
                  node.textContent = node.textContent.replace(
                    /[0-9]+/, String(ticket.number)
                  );
                }
              });
            }
          }
          if (screenId === 'd1' && data.day) {
            const section = document.getElementById('patients-list');
            const template = section && section.querySelector('.patient-row');
            if (section && template) {
              const rowTemplate = template.cloneNode(true);
              section.querySelectorAll('.patient-row').forEach((row) => row.remove());
              (data.day.items || []).forEach((item) => {
                const row = rowTemplate.cloneNode(true);
                const rawStatus = (item.status || '').toUpperCase();
                const outcome = ['DONE', 'COMPLETED'].includes(rawStatus)
                  ? 'done'
                  : ['ABSENT', 'NO_SHOW'].includes(rawStatus)
                    ? 'absent' : 'todo';
                const rowState = ['CALLED', 'IN_PROGRESS'].includes(rawStatus)
                  ? 'called' : outcome === 'todo' ? 'waiting' : outcome;
                const time = item.time || (item.number ? 'File n° ' + item.number : '');
                const source = item.type === 'APPOINTMENT' ? 'Rendez-vous' : 'File';
                row.dataset.status = outcome;
                row.dataset.state = rowState;
                row.dataset.itemId = item.id || '';
                row.dataset.itemType = item.type || '';
                row.classList.toggle('border-2', rowState === 'called');
                row.classList.toggle('border-light-primary', rowState === 'called');
                row.classList.toggle('border', rowState !== 'called');
                row.querySelector('[data-design-text-token="label-md"]').textContent = time;
                row.querySelector('.patient-name').textContent = item.patientName || '';
                const sourceBadge = row.querySelector('.patient-name')
                  .parentElement.parentElement.querySelector('span.rounded-full');
                if (sourceBadge) sourceBadge.textContent = source;
                const badge = row.querySelector('.status-badge');
                const badgeText = badge && badge.querySelector('span:last-child');
                const statusLabel = outcome === 'done'
                  ? 'Réalisé' : outcome === 'absent'
                    ? 'Absent' : rowState === 'called' ? 'Appelé' : 'En attente';
                if (badgeText) badgeText.textContent = statusLabel;
                if (badge) badge.className = 'status-badge shrink-0 px-2.5 py-1 rounded-full ' +
                  (outcome === 'done'
                    ? 'bg-light-status-done-container text-light-on-status-done-container'
                    : outcome === 'absent'
                      ? 'bg-light-status-cancelled-container text-light-on-status-cancelled-container'
                      : rowState === 'called'
                        ? 'bg-light-status-called-container text-light-on-status-called-container'
                        : 'bg-light-status-waiting-container text-light-on-status-waiting-container') +
                  ' font-label text-label-sm inline-flex items-center gap-1';
                row.removeAttribute('onclick');
                row.addEventListener('click', () => {
                  if (window.openSheet) window.openSheet(row, item.patientName || '', time, source);
                });
                section.appendChild(row);
              });
              if (window.updateCounts) window.updateCounts();
            }
            const summary = data.day;
            const all = document.querySelector('[data-filter="all"]');
            const done = document.querySelector('[data-filter="done"]');
            const absent = document.querySelector('[data-filter="absent"]');
            if (all) all.textContent = 'À voir ' + (summary.toSee || 0);
            if (done) done.textContent = 'Vus ' + (summary.seen || 0);
            if (absent) absent.textContent = 'Absents ' + (summary.absent || 0);
            const originalOpenSheet = window.openSheet;
            if (originalOpenSheet && !window.yirfoOpenSheetWrapped) {
              window.yirfoOpenSheetWrapped = true;
              window.openSheet = (row, name, time, source) => {
                originalOpenSheet(row, name, time, source);
                document.querySelectorAll('#patient-sheet button').forEach((button) => {
                  if (button.textContent.includes('Marquer')) {
                    button.dataset.itemId = row.dataset.itemId || '';
                    button.dataset.itemType = row.dataset.itemType || '';
                  }
                });
              };
              window.completeConsultation = () => {
                if (window.closeSheet) window.closeSheet();
              };
            }
          }
          if (screenId === 'd2' && data.day) {
            const item = (data.day.items || []).find((entry) =>
              entry.id === data.selectedItemId &&
              (!data.selectedItemType || entry.type === data.selectedItemType)
            ) || (data.day.items || [])[0];
            const main = document.querySelector('main');
            if (item && main) {
              const source = item.type === 'APPOINTMENT' ? 'Rendez-vous' : 'File';
              const status = (item.status || '').toUpperCase();
              const statusLabel = ['DONE', 'COMPLETED'].includes(status)
                ? 'Réalisé' : ['ABSENT', 'NO_SHOW'].includes(status)
                  ? 'Absent' : ['CALLED', 'IN_PROGRESS'].includes(status)
                    ? 'Appelé' : 'En attente';
              const name = main.querySelector('h1');
              const summary = main.querySelector('h1 + p');
              const number = main.querySelector('.rounded-md');
              if (name) name.textContent = item.patientName || '';
              if (summary) {
                summary.textContent = item.number
                  ? 'Ticket n° ' + item.number + ' · ' + statusLabel
                  : source + ' · ' + statusLabel;
              }
              if (number) number.textContent = item.number == null
                ? '—' : String(item.number);
              const fields = Array.from(
                main.querySelectorAll('div.flex.items-center.justify-between')
              );
              const setDetail = (label, value) => {
                const row = fields.find((entry) =>
                  entry.querySelector('span')?.textContent.trim() === label
                );
                const target = row && row.querySelector('span:last-child');
                if (target && value) target.textContent = value;
              };
              setDetail('Heure', item.time || '');
              setDetail('Source', source);
              main.querySelectorAll('button').forEach((button) => {
                const label = button.textContent.toLowerCase();
                if (label.includes('marquer réalisé') ||
                    label.includes('marquer absent')) {
                  button.dataset.itemId = item.id || '';
                  button.dataset.itemType = item.type || '';
                }
              });
            }
          }
          if (screenId === 'd3' && data.day) {
            const day = data.day;
            const total = (day.items || []).length;
            const done = document.getElementById('doc-done');
            const empty = document.getElementById('doc-empty');
            if (done) done.classList.toggle('hidden', total === 0);
            if (empty) empty.classList.toggle('hidden', total !== 0);
            const heading = done && done.querySelector('h2');
            if (heading) heading.textContent =
              'Journée terminée, ' + (day.seen || 0) + ' patients vus';
          }
          if (screenId === 'd4' && data.day) {
            const rows = document.querySelectorAll(
              'section[aria-label="Sélection multiple"] label'
            );
            (data.day.items || []).slice(0, rows.length).forEach((item, index) => {
              const row = rows[index];
              const status = (item.status || '').toUpperCase();
              const terminal = ['DONE', 'COMPLETED', 'ABSENT', 'NO_SHOW']
                .includes(status);
              const checkbox = row.querySelector('.row-check');
              const labels = row.querySelectorAll('p');
              const badge = row.querySelector('span.rounded-full');
              const badgeLabel = badge && badge.querySelector('span:last-child');
              const absent = ['ABSENT', 'NO_SHOW'].includes(status);
              row.dataset.itemId = item.id || '';
              row.dataset.itemType = item.type || '';
              row.dataset.status = status === 'CALLED' ? 'called' : 'waiting';
              if (checkbox) {
                checkbox.dataset.itemId = item.id || '';
                checkbox.dataset.itemType = item.type || '';
                checkbox.dataset.status = row.dataset.status;
                checkbox.checked = !terminal;
                checkbox.disabled = terminal;
              }
              if (labels[0]) labels[0].textContent = item.patientName || '';
              if (labels[1]) labels[1].textContent =
                item.time || (item.number ? 'File n° ' + item.number : '');
              if (badgeLabel) badgeLabel.textContent =
                absent ? 'Absent' : terminal ? 'Réalisé'
                  : status === 'CALLED' ? 'Appelé' : 'En attente';
              if (badge) badge.className =
                'shrink-0 px-2.5 py-1 rounded-full font-label text-label-sm inline-flex items-center gap-1 ' +
                (absent
                  ? 'bg-light-status-cancelled-container text-light-on-status-cancelled-container'
                  : terminal
                    ? 'bg-light-status-done-container text-light-on-status-done-container'
                    : status === 'CALLED'
                      ? 'bg-light-status-called-container text-light-on-status-called-container'
                      : 'bg-light-status-waiting-container text-light-on-status-waiting-container');
            });
            if (typeof syncSelectionUI === 'function') syncSelectionUI('all');
          }
          if (screenId === 'r1' && data.queue) {
            const queue = data.queue;
            const main = document.querySelector('main');
            const queueStatus = document.getElementById('queue-status-text');
            if (queueStatus) queueStatus.textContent =
              queue.queuePaused ? 'En pause' : 'Ouverte';
            const summary = main && Array.from(main.querySelectorAll('span'))
              .find((node) => node.textContent.includes('en attente'));
            if (summary) summary.textContent = (queue.waitingCount || 0) + ' en attente';
            const current = main &&
              main.querySelector('section[aria-label="Consultation en cours"]');
            const called = (queue.called || [])[0];
            if (current && called) {
              const text = current.querySelectorAll('p');
              if (text[0]) text[0].textContent = called.patientName || '';
              if (text[1]) text[1].textContent = called.doctorName || '';
              if (text[2]) text[2].textContent =
                called.source === 'APPOINTMENT' ? 'Rendez-vous' : 'File';
              const number = current.querySelector('div.rounded-lg');
              if (number) number.textContent = 'n° ' + called.number;
            }
            const upcoming = main &&
              main.querySelector('section[aria-label="Prochains patients"]');
            const list = upcoming && upcoming.querySelector('div.flex.flex-col.gap-3');
            const more = document.getElementById('more-queue-list');
            const template = list && list.querySelector('article') ||
              more && more.querySelector('article');
            if (list && more && template) {
              const cardTemplate = template.cloneNode(true);
              list.querySelectorAll(':scope > article').forEach((card) => card.remove());
              more.querySelectorAll('article').forEach((card) => card.remove());
              (queue.waiting || []).forEach((entry, index) => {
                const card = cardTemplate.cloneNode(true);
                const labels = card.querySelectorAll('p');
                const numberLabel = card.querySelector('div.w-11');
                if (numberLabel) numberLabel.textContent = String(entry.number);
                if (labels[0]) labels[0].textContent = entry.patientName || '';
                if (labels[1]) labels[1].textContent = entry.doctorName || '';
                if (labels[2]) labels[2].textContent =
                  'Attente ' + (entry.waitingMinutes || 0) + ' min';
                const target = index < 2 ? list : more;
                target.appendChild(card);
              });
              const followCount = upcoming.querySelector('h2 + span');
              if (followCount) followCount.textContent = (queue.waiting || []).length + ' patients';
            }
            const metrics = Array.from(main.querySelectorAll('span'));
            const completed = metrics.find((node) => node.textContent.includes('terminées'));
            if (completed) completed.textContent = queue.doneToday + ' terminées';
            if (window.callNextPatient) window.callNextPatient = () => {};
          }
          if (screenId === 'r4' && data.queue) {
            const paused = Boolean(data.queue.queuePaused);
            const badges = Array.from(document.querySelectorAll('span'))
              .filter((node) => ['En ligne', 'En pause'].includes(node.textContent.trim()));
            badges.forEach((badge) => {
              badge.textContent = paused ? 'En pause' : 'En ligne';
            });
            document.querySelectorAll('button').forEach((button) => {
              if (!/mettre en pause|reprendre/i.test(button.textContent)) return;
              const actionLabel = button.querySelector(
                '[data-design-text-token="label-lg"]'
              );
              if (actionLabel) actionLabel.textContent =
                paused ? 'Reprendre' : 'Mettre en pause';
              else button.textContent = paused ? 'Reprendre' : 'Mettre en pause';
            });
            const callButton = Array.from(document.querySelectorAll('button'))
              .find((button) => button.textContent.includes('Appel désactivé'));
            if (callButton) callButton.disabled = paused;
          }
          if (screenId === 'r5' && data.queue) {
            const called = (data.queue.called || [])[0];
            const calledNumber = document.getElementById('tv-called-number');
            const room = document.getElementById('tv-called-room');
            if (called && calledNumber) {
              calledNumber.textContent = String(called.number);
            }
            if (called && room && called.doctorName) room.textContent = called.doctorName;
            const numbers = Array.from(document.querySelectorAll('main span'))
              .filter((node) => /^n° *[0-9]+\$/i.test(node.textContent.trim()));
            (data.queue.waiting || []).slice(0, 2).forEach((entry, index) => {
              if (numbers[index]) numbers[index].textContent = 'n° ' + entry.number;
            });
            const waitingCount = Array.from(document.querySelectorAll('main p'))
              .find((node) => node.textContent.includes('autres patients'));
            if (waitingCount) {
              const extra = Math.max(0, (data.queue.waiting || []).length - 2);
              waitingCount.textContent = '+' + extra + ' autres patients en attente';
            }
          }
          if (screenId === 'a2' && Array.isArray(data.staff)) {
            const section = document.querySelector('section[aria-label="Comptes du personnel"]');
            const template = section && section.querySelector('article[data-role="doctor"]');
            if (section && template) {
              const cardTemplate = template.cloneNode(true);
              section.querySelectorAll('article.staff-card')
                .forEach((node) => node.remove());
              data.staff.forEach((member) => {
                const card = cardTemplate.cloneNode(true);
                const role = (member.role || '').toLowerCase();
                const roleLabel = role === 'admin' ? 'Admin' :
                  role === 'doctor' ? 'Médecin' : 'Réceptionniste';
                const name = card.querySelector('h2');
                const badge = card.querySelector('h2 + span');
                const details = card.querySelector('p');
                const toggle = card.querySelector('[role="switch"]');
                card.dataset.role = role;
                card.dataset.userId = member.id || '';
                card.addEventListener('click', (event) => {
                  if (event.target.closest('[role="switch"]')) return;
                  navigate('/screens/a4?userId=' +
                    encodeURIComponent(member.id || ''));
                });
                if (name) name.textContent = member.name || '';
                if (badge) badge.textContent = roleLabel + (member.isOwner ? ' · Propriétaire' : '');
                if (details) details.textContent = (member.email || '') + ' · ' +
                  (member.isActive ? 'Actif' : 'Inactif');
                if (toggle) {
                  toggle.dataset.userId = member.id || '';
                  toggle.setAttribute('aria-checked', member.isActive ? 'true' : 'false');
                  toggle.setAttribute('aria-label',
                    (member.isActive ? 'Désactiver ' : 'Activer ') + (member.name || ''));
                  toggle.hidden = member.isOwner;
                }
                section.appendChild(card);
              });
            }
          }
          if (screenId === 'a4' && Array.isArray(data.staff)) {
            const member = data.staff.find(
              (item) => item.id === data.userId
            );
            const main = document.querySelector('main');
            if (member && main) {
              const title = main.querySelector('h1');
              const message = main.querySelector('h1 + p');
              const ownerWarning = document.getElementById('last-admin-err');
              if (title) title.textContent = 'Désactiver ' +
                (member.name || 'ce compte') + ' ?';
              if (message) message.textContent = member.email
                ? member.email + ' sera déconnecté et ne pourra plus accéder à l’application.'
                : 'Ce compte sera déconnecté et ne pourra plus accéder à l’application.';
              if (ownerWarning) ownerWarning.hidden = member.isOwner !== true;
            }
          }
          if (screenId === 'a6' && Array.isArray(data.doctors)) {
            const doctor = data.doctors.find(
              (item) => item.id === data.selectedDoctorId
            ) || data.doctors[0];
            if (doctor) {
              const main = document.querySelector('main');
              const heading = main && main.querySelector('h2');
              if (heading) heading.textContent = doctor.fullName || '';
              const speciality = main && Array.from(main.querySelectorAll('p'))
                .find((node) => node.textContent.includes('Médecin'));
              if (speciality && doctor.speciality) {
                speciality.textContent = 'Médecin · ' + doctor.speciality;
              }
              const dayNumbers = {
                Dim: 0, Lun: 1, Mar: 2, Mer: 3, Jeu: 4, Ven: 5, Sam: 6
              };
              const windows = doctor.schedule || [];
              const daySet = new Set(windows.map((window) => window.weekday));
              document.querySelectorAll('[data-day]').forEach((button) => {
                const enabled = daySet.has(dayNumbers[button.dataset.day]);
                button.setAttribute('aria-pressed', enabled ? 'true' : 'false');
                button.classList.toggle('bg-light-primary-container', enabled);
                button.classList.toggle('text-light-on-primary-container', enabled);
                button.classList.toggle('bg-light-surface-container-low', !enabled);
                button.classList.toggle('text-light-on-surface-variant', !enabled);
              });
              const morning = windows.find(
                (window) => Number(window.start.slice(0, 2)) < 12
              );
              const afternoon = windows.find(
                (window) => Number(window.start.slice(0, 2)) >= 12
              );
              const setSelect = (selector, value) => {
                const select = document.querySelector(selector);
                if (select && value &&
                    Array.from(select.options).some((option) => option.value === value)) {
                  select.value = value;
                }
              };
              setSelect('select[aria-label="Début matin"]', morning && morning.start);
              setSelect('select[aria-label="Fin matin"]', morning && morning.end);
              setSelect('select[aria-label="Début après-midi"]', afternoon && afternoon.start);
              setSelect('select[aria-label="Fin après-midi"]', afternoon && afternoon.end);
              setSelect('#slot-duration', String(doctor.slotMinutes || ''));
              const setToggle = (selector, enabled) => {
                const toggle = document.querySelector(selector);
                if (!toggle) return;
                toggle.setAttribute('aria-checked', enabled ? 'true' : 'false');
                toggle.classList.toggle('justify-end', enabled);
                toggle.classList.toggle('justify-start', !enabled);
                toggle.classList.toggle('bg-light-primary-container', enabled);
                toggle.classList.toggle('bg-light-surface-container-high', !enabled);
                const thumb = toggle.firstElementChild;
                if (thumb) {
                  thumb.classList.toggle('bg-light-primary', enabled);
                  thumb.classList.toggle('bg-light-on-surface-variant', !enabled);
                }
                const row = document.getElementById(
                  selector === '#toggle-am' ? 'am-selects' : 'pm-selects'
                );
                if (row) {
                  row.classList.toggle('opacity-40', !enabled);
                  row.classList.toggle('pointer-events-none', !enabled);
                }
              };
              setToggle('#toggle-am', Boolean(morning));
              setToggle('#toggle-pm', Boolean(afternoon));
            }
          }
          if (screenId === 'a5' && data.clinic) {
            const clinic = data.clinic;
            const setValue = (selector, value) => {
              const input = document.querySelector(selector);
              if (input && value != null) input.value = value;
            };
            setValue('#cl-name', clinic.name);
            setValue('#cl-addr', clinic.address);
            setValue('#cl-city', clinic.city);
            const hours = clinic.openingHours || [];
            const weekday = hours.find((entry) => entry.weekday >= 1 && entry.weekday <= 5);
            const saturday = hours.find((entry) => entry.weekday === 6);
            const sunday = hours.find((entry) => entry.weekday === 0);
            const setHours = (selector, entry) => {
              const selects = document.querySelectorAll(selector + ' select');
              if (entry && selects.length === 2) {
                selects[0].value = entry.open;
                selects[1].value = entry.close;
              }
            };
            setHours('#hours-week', weekday);
            setHours('#hours-sat', saturday);
            setHours('#hours-sun', sunday);
            const sundayToggle = document.querySelector('[aria-label="Ouvert Dimanche"]');
            if (sundayToggle) sundayToggle.setAttribute('aria-checked', sunday ? 'true' : 'false');
            const code = document.querySelector('[data-clinic-code]');
            if (code && clinic.code) code.textContent = clinic.code;
          }
          if (screenId === 'a7' && Array.isArray(data.auditEntries)) {
            const first = document.querySelector('main article');
            const container = first && first.parentElement;
            if (container && first) {
              const template = first.cloneNode(true);
              container.querySelectorAll('article').forEach((node) => node.remove());
              data.auditEntries.forEach((entry) => {
                const item = template.cloneNode(true);
                const title = item.querySelector('h2, h3');
                const detail = item.querySelector('p');
                if (title) title.textContent = entry.action || '';
                if (detail) detail.textContent =
                  [entry.actorName, entry.actorRole, entry.at].filter(Boolean).join(' · ');
                container.appendChild(item);
              });
            }
          }
          if (screenId === 'sa2' && Array.isArray(data.clinics)) {
            const main = document.querySelector('main');
            const template = main && main.querySelector('article');
            if (main && template) {
              const cardTemplate = template.cloneNode(true);
              main.querySelectorAll('article').forEach((node) => node.remove());
              data.clinics.forEach((clinic) => {
                const card = cardTemplate.cloneNode(true);
                const title = card.querySelector('h2');
                const paragraphs = card.querySelectorAll('p');
                if (title) title.textContent = clinic.name || '';
                if (paragraphs[0]) paragraphs[0].textContent = clinic.city || '';
                if (paragraphs[1]) paragraphs[1].textContent = clinic.status || '';
                if (clinic.id) card.dataset.clinicId = clinic.id;
                main.appendChild(card);
              });
            }
          }
          if (screenId === 'sa3' && data.clinic) {
            const clinic = data.clinic;
            const main = document.querySelector('main');
            const title = main && main.querySelector('h1');
            if (title) title.textContent = clinic.name || '';
            const text = main && main.querySelectorAll('p');
            if (text && text.length > 0) text[0].textContent = clinic.city || '';
            if (text && text.length > 1) text[1].textContent = clinic.address || '';
          }
        };
        const targets = $targets;
        const submitFallback = $submitFallback;
        const workflowActions = {
          m1: [['continuer', 'onboardClinic'], ['envoyer', 'onboardClinic']],
          m4: [['continuer', 'joinClinic'], ['rejoindre', 'joinClinic']],
          p2: [['sainte-marie', 'chooseClinic'], ['polyclinique', 'chooseClinic'], ['flamboyants', 'chooseClinic']],
          p8: [['activer', 'activateTicket'], ['commencer', 'activateTicket']],
          p9: [['annuler mon ticket', 'confirmCancelTicket']],
          p12: [['oui, annuler', 'cancelTicket'], ['confirmer l’annulation', 'cancelTicket']],
          p3: [['dr.', 'chooseDoctor'], ['médecin', 'chooseDoctor']],
          p4: [['09:', 'selectSlot'], ['10:', 'selectSlot'], ['11:', 'selectSlot'], ['12:', 'selectSlot'], ['13:', 'selectSlot'], ['14:', 'selectSlot'], ['15:', 'selectSlot'], ['16:', 'selectSlot']],
          p5: [['confirmer', 'bookAppointment'], ['réserver', 'bookAppointment']],
          p6: [['voir le qr', 'showAppointmentQr'], ['qr code', 'showAppointmentQr'], ['annuler', 'requestCancelAppointment']],
          p7: [['confirmer l’annulation', 'cancelAppointment']],
          sa2: [['clinique espoir', 'openPlatformClinic'], ['notre-dame', 'openPlatformClinic'], ['flamboyants', 'openPlatformClinic'], ['appliquer', 'filterPlatformClinics']],
          sa3: [['valider la demande', 'approveClinic'], ['valider', 'approveClinic'], ['confirmer le refus', 'suspendClinic'], ['suspendre', 'suspendClinic'], ['réactiver', 'reactivateClinic']],
          sa5: [['validations', 'auditValidations'], ['suspensions', 'auditSuspensions'], ['créations', 'auditCreations']],
          sa4: [['créer la clinique', 'createClinic']],
          a3: [['créer le compte', 'createStaff']],
          a2: [['désactiver', 'disableStaff'], ['activer', 'setStaffActive']],
          a4: [['désactiver', 'disableStaff'], ['confirmer', 'disableStaff']],
          a5: [['enregistrer', 'saveClinic']],
          a6: [['dr.', 'chooseAdminDoctor'], ['enregistrer le planning', 'saveDoctorSchedule']],
          d1: [['marquer réalisé', 'markPatientDone'], ['marquer absent', 'markPatientAbsent']],
          d2: [['marquer réalisé', 'markPatientDone'], ['marquer absent', 'markPatientAbsent']],
          d4: [['annuler', 'undoDoctorBatch']],
          a7: [['file & patients', 'auditQueue'], ['planning', 'auditSchedule'], ['accès', 'auditSecurity']],
          r1: [['appeler le suivant', 'callNext']],
          r2: [['créer le ticket', 'createWalkIn']],
          r4: [['mettre en pause', 'pauseQueue'], ['reprendre', 'resumeQueue']],
        };
        const currentValues = () => [
          ...Array.from(document.querySelectorAll('input, select, textarea'))
            .filter((field) =>
              field.type !== 'hidden' && field.type !== 'file')
            .map((field) => field.value),
          ...Array.from(document.querySelectorAll('[data-day][aria-pressed="true"]'))
            .map((field) => field.getAttribute('data-day') || ''),
          ...Array.from(document.querySelectorAll('[role="switch"]'))
            .map((field) => field.getAttribute('aria-checked') || 'false'),
        ];
        const send = (data) => {
          const payload = {screenId, ...data};
          if (window.YirfoBridge) {
            window.YirfoBridge.postMessage(JSON.stringify(payload));
            return true;
          }
          if (window.top && window.top !== window) {
            window.top.postMessage({
              source: 'yirfo_reference_screen',
              payload
            }, '*');
            return true;
          }
          return false;
        };
        if (screenId === 'r3') {
          const scanner = document.querySelector(
            'section[aria-label="Scanner QR code"]'
          );
          if (scanner && !scanner.dataset.manualEntryBound) {
            scanner.dataset.manualEntryBound = 'true';
            scanner.addEventListener('click', () => {
              send({type: 'action', action: 'openQrScanner'});
            });
          }
        }
        if (screenId === 'p4' && window.selectDay && !window.yirfoSelectDayWrapped) {
          window.yirfoSelectDayWrapped = true;
          const selectDay = window.selectDay;
          window.selectDay = (dateKey, shortLabel, fullLabel) => {
            selectDay(dateKey, shortLabel, fullLabel);
            send({
              type: 'action',
              action: 'selectAppointmentDate',
              values: [dateKey]
            });
          };
        }
        const navigate = (path) => {
          if (!send({type: 'navigate', path})) {
            window.top.location = '#' + path;
          }
        };
        document.addEventListener('click', (event) => {
          const control = event.target.closest('button, a, [role="button"], [onclick]');
          if (!control || control.type === 'submit') return;
          const label = (control.innerText || control.getAttribute('aria-label') || '').trim().toLowerCase();
          if (screenId === 'd4' && label.includes('confirmer') &&
              !document.getElementById('confirm-dialog')?.classList.contains('hidden')) {
            event.preventDefault();
            const selected = Array.from(
              document.querySelectorAll('.row-check:checked:not(:disabled)')
            );
            const values = selected.flatMap((checkbox) => [
              checkbox.dataset.itemType || '',
              checkbox.dataset.itemId || ''
            ]);
            const title = document.getElementById('confirm-title');
            const action = title && title.textContent.toLowerCase().includes('absent')
              ? 'markSelectedAbsent' : 'markSelectedDone';
            document.getElementById('confirm-dialog').classList.add('hidden');
            send({type: 'action', action, values});
            return;
          }
          const theme = [
            ['système', 'system'],
            ['clair', 'light'],
            ['sombre', 'dark'],
          ].find(([word]) => label.includes(word));
          if (theme && send({type: 'theme', mode: theme[1]})) {
            event.preventDefault();
            return;
          }
          if (label.includes('déconnexion')) {
            event.preventDefault();
            if (!send({type: 'logout'})) navigate('/login?functional=true');
            return;
          }
          let workflow = (workflowActions[screenId] || [])
            .find(([keyword]) => label.includes(keyword));
          if (screenId === 'p1' && control.dataset.appointmentId) {
            workflow = ['', 'showAppointmentQr'];
          } else if (screenId === 'p2' && control.dataset.clinicId) {
            workflow = ['', 'chooseClinic'];
          } else if (screenId === 'p3' && control.dataset.doctorId) {
            workflow = ['', 'chooseDoctor'];
          } else if (screenId === 'sa2' &&
              control.closest('[data-clinic-id]')) {
            workflow = ['', 'openPlatformClinic'];
          }
          if (screenId === 'a2' &&
              control.matches('[role="switch"][data-user-id]')) {
            workflow = [
              '',
              control.getAttribute('aria-checked') === 'true'
                ? 'disableStaff' : 'setStaffActive'
            ];
          }
          if (!workflow && screenId === 'p4' && control.closest('footer')) {
            workflow = ['', 'selectSlot'];
          }
          if (workflow) {
            event.preventDefault();
            const values = currentValues();
            const recordId = control.dataset.appointmentId ||
              control.dataset.userId || control.dataset.doctorId ||
              control.dataset.itemId ||
              control.dataset.clinicId ||
              control.closest('[data-clinic-id]')?.dataset.clinicId;
            if (control.dataset.itemType) values.unshift(control.dataset.itemType);
            if (recordId) {
              values.unshift(recordId);
            }
            const isSubmit = workflow[1] === 'onboardClinic' ||
              workflow[1] === 'joinClinic' ||
              workflow[1] === 'createClinic' ||
              workflow[1] === 'createStaff' ||
              workflow[1] === 'createWalkIn';
            send({
              type: isSubmit ? 'submit' : 'action',
              action: workflow[1],
              values: isSubmit ? values : [
                recordId || label,
                ...values
              ]
            });
            return;
          }
          for (const [keyword, path] of Object.entries(targets)) {
            if (label.includes(keyword)) {
              event.preventDefault();
              let targetPath = path;
              if (screenId === 'm2' && path === '/screens/m3') {
                const query = new URLSearchParams();
                if (clinicCode) query.set('clinicCode', clinicCode);
                if (clinicName) query.set('clinicName', clinicName);
                const parameters = query.toString();
                if (parameters) targetPath += '?' + parameters;
              }
              navigate(targetPath);
              return;
            }
          }
        }, true);
        document.addEventListener('submit', (event) => {
          event.preventDefault();
          const values = Array.from(
            event.target.querySelectorAll('input, select, textarea')
          ).filter((field) => field.type !== 'hidden')
            .map((field) => field.value);
          if (!send({type: 'submit', values}) && submitFallback) {
            window.top.location = '#' + submitFallback;
          }
        }, true);
      })();
    </script>
  ''';
}

String _navigationGroup(String screenId) => switch (screenId) {
  final id when id.startsWith('p') => 'patient',
  final id when id.startsWith('d') => 'doctor',
  final id when id.startsWith('a') => 'admin',
  final id when id.startsWith('sa') => 'superAdmin',
  final id when id.startsWith('r') => 'reception',
  _ => '',
};

String _today() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

const _screenSubmitRoutes = <String, String>{
  'a3': '/screens/a2',
  'a5': '/screens/a5',
  'a6': '/screens/a5',
  'a8': '/screens/a1',
  'm1': '/screens/m2',
  'm4': '/screens/p2',
  'p4': '/screens/p5',
  'p5': '/screens/p6',
  'p8': '/screens/p9',
  'p12': '/screens/p9',
  'r2': '/screens/r1',
  'r4': '/screens/r1',
  'sa2': '/screens/sa2',
  'sa3': '/screens/sa1',
  'sa4': '/screens/sa1',
};

const _sharedNavigationTargets = <String, Map<String, String>>{
  'patient': {
    'accueil': '/screens/p1',
    'cliniques': '/screens/p2',
    'rendez-vous': '/screens/p6',
    'historique': '/screens/p13',
    'profil': '/screens/p15',
    'notifications': '/screens/p14',
  },
  'doctor': {
    'patients': '/screens/d1',
    'journée': '/screens/d1',
    'historique': '/screens/d5',
    'profil': '/screens/d6',
  },
  'admin': {
    'aperçu': '/screens/a1',
    'personnel': '/screens/a2',
    'ma clinique': '/screens/a5',
    'audit': '/screens/a7',
  },
  'superAdmin': {
    'accueil': '/screens/sa1',
    'cliniques': '/screens/sa2',
    'journal': '/screens/sa5',
    'profil': '/screens/sa6',
  },
  'reception': {
    'file': '/screens/r1',
    'rdv': '/screens/r2',
    'sans rdv': '/screens/r2',
    'paramètres': '/screens/r6',
  },
};

const _navigationTargets = <String, Map<String, String>>{
  '1': {'commencer': '/screens/2', 'continuer': '/screens/2'},
  '2': {
    'mot de passe oublié': '/forgot-password',
    'créer un compte': '/register',
    'nouveau patient': '/register',
    'inscrire ma clinique': '/screens/m1',
  },
  '3': {'déjà un compte': '/login', 'me connecter': '/login'},
  '4': {'retour': '/login'},
  '5': {'se connecter': '/login', 'connexion': '/login'},
  '6': {'retour': '/login'},
  '7': {'reconnecter': '/login', 'connexion': '/login'},
  'p1': {
    'prendre un rendez-vous': '/screens/p2',
    'clinique': '/screens/p2',
    'ticket': '/screens/p8',
  },
  'p2': {'rejoindre': '/screens/m4', 'clinique': '/screens/p3'},
  'p3': {
    'créneau': '/screens/p4',
    'médecin': '/screens/p4',
    'dr. issa': '/screens/p4',
    'dr. mariam': '/screens/p4',
    'retour': '/screens/p2',
  },
  'p4': {
    'confirmer': '/screens/p5',
    'suivant': '/screens/p5',
    'continuer': '/screens/p5',
  },
  'p5': {'confirmer': '/screens/p6', 'réserver': '/screens/p6'},
  'p6': {
    'qr': '/screens/p7',
    'code qr': '/screens/p7',
    'annuler': '/screens/p7',
  },
  'p7': {
    'confirmer': '/screens/p6',
    'retour': '/screens/p6',
    'rendez-vous': '/screens/p6',
  },
  'p8': {'activer': '/screens/p9', 'commencer': '/screens/p9'},
  'p9': {'annuler': '/screens/p12', 'appeler': '/screens/p10'},
  'p10': {'terminer': '/screens/p11'},
  'p11': {'accueil': '/screens/p1', 'retour': '/screens/p1'},
  'p12': {'confirmer': '/screens/p9', 'annuler': '/screens/p9'},
  'p13': {'notification': '/screens/p14', 'profil': '/screens/p15'},
  'p14': {'profil': '/screens/p15', 'retour': '/screens/p13'},
  'p15': {'rendez-vous': '/screens/p6', 'notification': '/screens/p14'},
  'r1': {
    'ticket': '/screens/r2',
    'scanner': '/screens/r3',
    'pause': '/screens/r4',
    'appeler le suivant': '/screens/r2',
    'paramètres': '/screens/r6',
  },
  'r2': {'retour': '/screens/r1', 'file': '/screens/r1'},
  'r3': {'retour': '/screens/r1', 'file': '/screens/r1'},
  'r4': {'reprendre': '/screens/r1', 'reprise': '/screens/r1'},
  'r5': {'retour': '/screens/r1'},
  'r6': {'mot de passe': '/change-password', 'retour': '/screens/r1'},
  'd1': {
    'historique': '/screens/d5',
    'sélection': '/screens/d4',
    'fatou': '/screens/d2',
  },
  'd2': {
    'fermer': '/screens/d1',
    'terminer': '/screens/d3',
    'absence': '/screens/d3',
  },
  'd3': {
    'voir l’historique': '/screens/d5',
    'voir historique': '/screens/d5',
    'retour': '/screens/d1',
    'journée': '/screens/d1',
  },
  'd4': {'appliquer': '/screens/d1', 'confirmer': '/screens/d1'},
  'd5': {'profil': '/screens/d6', 'retour': '/screens/d1'},
  'd6': {'mot de passe': '/change-password', 'retour': '/screens/d1'},
  'a1': {
    'personnel': '/screens/a2',
    'clinique': '/screens/a5',
    'audit': '/screens/a7',
    'paramètre': '/screens/a8',
  },
  'a2': {
    'ajouter': '/screens/a3',
    'inviter': '/screens/a3',
    'transférer': '/screens/a3',
    'désactiver': '/screens/a4',
  },
  'a3': {'créer': '/screens/a2', 'enregistrer': '/screens/a2'},
  'a4': {'confirmer': '/screens/a2', 'annuler': '/screens/a2'},
  'a5': {'planning': '/screens/a6', 'médecin': '/screens/a6'},
  'a6': {'retour': '/screens/a5'},
  'a7': {'retour': '/screens/a1'},
  'a8': {'mot de passe': '/change-password', 'retour': '/screens/a1'},
  'm1': {'inscrire': '/screens/m2', 'envoyer': '/screens/m2'},
  'm2': {'statut': '/screens/m3', 'continuer': '/screens/m3'},
  'm3': {'connexion': '/login'},
  'm4': {'rejoindre': '/screens/p2', 'confirmer': '/screens/p2'},
  'sa1': {
    'clinique': '/screens/sa2',
    'journal': '/screens/sa5',
    'profil': '/screens/sa6',
  },
  'sa2': {'détail': '/screens/sa3', 'clinique': '/screens/sa3'},
  'sa3': {'modifier': '/screens/sa4', 'créer': '/screens/sa4'},
  'sa4': {'créer': '/screens/sa1', 'enregistrer': '/screens/sa1'},
  'sa5': {'profil': '/screens/sa6', 'retour': '/screens/sa1'},
  'sa6': {'mot de passe': '/change-password', 'retour': '/screens/sa1'},
  's1': {'réessayer': '/login', 'hors ligne': '/screens/s5'},
  's2': {'réessayer': '/login', 'retour à l’accueil': '/screens/p1'},
  's3': {'retour': '/login', 'accueil': '/screens/p1'},
  's4': {
    'vérifier la disponibilité': '/login',
    'réessayer': '/login',
    'retour': '/login',
  },
  's6': {'annuler': '/screens/s6', 'réessayer': '/screens/s6'},
};
