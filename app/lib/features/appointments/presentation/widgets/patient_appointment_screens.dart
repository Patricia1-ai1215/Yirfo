import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../../clinics/domain/entities/clinic.dart';
import '../../domain/entities/appointment_entities.dart';
import '../bloc/patient_appointments_bloc.dart';

class PatientAppointmentScreens extends StatefulWidget {
  const PatientAppointmentScreens({required this.screenId, super.key});

  final String screenId;

  @override
  State<PatientAppointmentScreens> createState() =>
      _PatientAppointmentScreensState();
}

class _PatientAppointmentScreensState extends State<PatientAppointmentScreens> {
  String? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uri = GoRouterState.of(context).uri;
    final clinicId = uri.queryParameters['clinicId'] ?? '';
    final doctorId = uri.queryParameters['doctorId'] ?? '';
    final appointmentId = uri.queryParameters['appointmentId'] ?? '';
    final request = '${widget.screenId}|$clinicId|$doctorId|$appointmentId';
    if (request == _lastRequest) return;
    _lastRequest = request;

    final bloc = context.read<PatientAppointmentsBloc>();
    switch (widget.screenId) {
      case 'p3':
        if (clinicId.isNotEmpty) {
          bloc.add(ClinicAppointmentContextRequested(clinicId));
        }
        break;
      case 'p4':
        if (clinicId.isNotEmpty && doctorId.isNotEmpty) {
          bloc.add(
            AppointmentSlotsRequested(
              clinicId: clinicId,
              doctorId: doctorId,
              date: bloc.state.selectedDate,
            ),
          );
        }
        break;
      case 'p6':
      case 'p1':
      case 'p13':
      case 'p14':
        bloc.add(const MyAppointmentsRequested());
        break;
      case 'p7':
        if (appointmentId.isNotEmpty) {
          bloc.add(AppointmentQrRequested(appointmentId));
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    return switch (widget.screenId) {
      'p1' => const _PatientHomeScreen(),
      'p3' => _ClinicDetailsScreen(
        clinicId: uri.queryParameters['clinicId'] ?? '',
      ),
      'p4' => _AppointmentSlotsScreen(
        clinicId: uri.queryParameters['clinicId'] ?? '',
        doctorId: uri.queryParameters['doctorId'] ?? '',
      ),
      'p5' => _AppointmentConfirmationScreen(
        clinicId: uri.queryParameters['clinicId'] ?? '',
        clinicName: uri.queryParameters['clinicName'] ?? '',
        doctorId: uri.queryParameters['doctorId'] ?? '',
        doctorName: uri.queryParameters['doctorName'] ?? 'Votre médecin',
        date: uri.queryParameters['date'] ?? '',
        startTime: uri.queryParameters['startTime'] ?? '',
        endTime: uri.queryParameters['endTime'] ?? '',
      ),
      'p6' => const _MyAppointmentsScreen(),
      'p13' => const _MyAppointmentsScreen(),
      'p14' => const _PatientNotificationsScreen(),
      'p7' => _AppointmentQrScreen(
        appointmentId: uri.queryParameters['appointmentId'] ?? '',
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _PatientHomeScreen extends StatelessWidget {
  const _PatientHomeScreen();

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
    builder: (context, state) {
      if (state.appointmentsStatus == RequestStatus.loading &&
          state.appointments.isEmpty) {
        return const _LoadingCard(label: 'Chargement de vos rendez-vous…');
      }
      if (state.appointmentsStatus == RequestStatus.failure &&
          state.appointments.isEmpty) {
        return _PromptCard(
          icon: Icons.cloud_off_outlined,
          title: 'Accueil indisponible',
          message:
              state.appointmentsError ??
              'Impossible de charger vos rendez-vous.',
          action: 'Réessayer',
          onPressed: () => context.read<PatientAppointmentsBloc>().add(
            const MyAppointmentsRequested(),
          ),
        );
      }

      ClinicAppointment? nextAppointment;
      for (final appointment in state.appointments) {
        if (appointment.status == 'BOOKED') {
          nextAppointment = appointment;
          break;
        }
      }
      final appointment = nextAppointment;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (appointment != null)
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.event_available_outlined),
                    ),
                    title: const Text('Votre prochain rendez-vous'),
                    subtitle: Text(
                      '${appointment.doctorName ?? 'Consultation'}\n'
                      '${_displayDate(appointment.date)} · '
                      '${appointment.startTime}',
                    ),
                    isThreeLine: true,
                    onTap: () => context.go(
                      _location('p7', {'appointmentId': appointment.id}),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.sm,
                      0,
                      AppSpacing.sm,
                      AppSpacing.sm,
                    ),
                    child: FilledButton.tonalIcon(
                      onPressed: () => context.go(
                        _location('p7', {'appointmentId': appointment.id}),
                      ),
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Afficher les détails et le QR'),
                    ),
                  ),
                ],
              ),
            )
          else
            _PromptCard(
              icon: Icons.event_available_outlined,
              title: 'Aucun rendez-vous à venir',
              message:
                  'Choisissez une clinique pour consulter les disponibilités.',
              action: 'Trouver une clinique',
              onPressed: () => context.go('/screens/p2'),
            ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: () => context.go('/screens/p2'),
            icon: const Icon(Icons.add),
            label: const Text('Prendre un rendez-vous'),
          ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/p2?destination=p8'),
            icon: const Icon(Icons.confirmation_number_outlined),
            label: const Text('Prendre un ticket'),
          ),
        ],
      );
    },
  );
}

class _PatientNotificationsScreen extends StatelessWidget {
  const _PatientNotificationsScreen();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
        builder: (context, state) {
          if (state.appointmentsStatus == RequestStatus.loading &&
              state.appointments.isEmpty) {
            return const _LoadingCard(label: 'Chargement des rappels…');
          }
          if (state.appointmentsStatus == RequestStatus.failure &&
              state.appointments.isEmpty) {
            return _PromptCard(
              icon: Icons.cloud_off_outlined,
              title: 'Rappels indisponibles',
              message:
                  state.appointmentsError ??
                  'Impossible de charger vos rendez-vous.',
              action: 'Réessayer',
              onPressed: () => context.read<PatientAppointmentsBloc>().add(
                const MyAppointmentsRequested(),
              ),
            );
          }
          final booked = state.appointments
              .where((appointment) => appointment.status == 'BOOKED')
              .toList(growable: false);
          if (booked.isEmpty) {
            return const _PromptCard(
              icon: Icons.notifications_none,
              title: 'Aucun rappel',
              message:
                  'Les rappels affichés ici sont générés à partir de vos '
                  'rendez-vous confirmés. Les notifications push ne sont pas '
                  'encore configurées.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _PromptCard(
                icon: Icons.info_outline,
                title: 'Rappels de rendez-vous',
                message:
                    'Ces informations proviennent de vos rendez-vous. '
                    'Les notifications push et leur statut de lecture ne sont '
                    'pas disponibles.',
              ),
              for (final appointment in booked)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.event_available_outlined),
                    ),
                    title: Text(
                      appointment.doctorName ?? 'Rendez-vous confirmé',
                    ),
                    subtitle: Text(
                      '${_displayDate(appointment.date)} · '
                      '${appointment.startTime}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(
                      _location('p7', {'appointmentId': appointment.id}),
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: () => context.read<PatientAppointmentsBloc>().add(
                  const MyAppointmentsRequested(),
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Actualiser'),
              ),
            ],
          );
        },
      );
}

class _ClinicDetailsScreen extends StatelessWidget {
  const _ClinicDetailsScreen({required this.clinicId});

  final String clinicId;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
    builder: (context, state) {
      if (clinicId.isEmpty) {
        return _PromptCard(
          icon: Icons.local_hospital_outlined,
          title: 'Choisissez une clinique',
          message: 'Sélectionnez d’abord une clinique pour voir ses médecins.',
          action: 'Voir les cliniques',
          onPressed: () => context.go('/screens/p2'),
        );
      }
      if (state.clinicStatus == RequestStatus.loading) {
        return const _LoadingCard(label: 'Chargement de la clinique…');
      }
      if (state.clinicStatus == RequestStatus.failure) {
        return _PromptCard(
          icon: Icons.cloud_off_outlined,
          title: 'Clinique indisponible',
          message: state.clinicError ?? 'Impossible de charger cette clinique.',
          action: 'Réessayer',
          onPressed: () => context.read<PatientAppointmentsBloc>().add(
            ClinicAppointmentContextRequested(clinicId),
          ),
        );
      }
      final clinic = state.clinic;
      if (clinic == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ClinicSummaryCard(clinic: clinic),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Médecins disponibles',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (state.doctorsStatus == RequestStatus.loading)
            const _LoadingCard(label: 'Chargement des médecins…')
          else if (state.doctorsStatus == RequestStatus.failure)
            _PromptCard(
              icon: Icons.cloud_off_outlined,
              title: 'Médecins indisponibles',
              message:
                  state.doctorsError ?? 'Impossible de charger les médecins.',
              action: 'Réessayer',
              onPressed: () => context.read<PatientAppointmentsBloc>().add(
                ClinicAppointmentContextRequested(clinicId),
              ),
            )
          else if (state.doctors.isEmpty)
            const _PromptCard(
              icon: Icons.person_search_outlined,
              title: 'Aucun médecin disponible',
              message: 'Cette clinique n’a pas encore publié de planning.',
            )
          else
            for (final doctor in state.doctors)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.medical_services_outlined),
                  ),
                  title: Text(doctor.fullName),
                  subtitle: Text(
                    '${doctor.speciality} · ${doctor.slotMinutes} min',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(
                    _location('p4', {
                      'clinicId': clinicId,
                      'doctorId': doctor.id,
                    }),
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _ClinicSummaryCard extends StatelessWidget {
  const _ClinicSummaryCard({required this.clinic});

  final Clinic clinic;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final address = [
      clinic.address,
      clinic.city,
    ].where((part) => part.trim().isNotEmpty).join(', ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: const Icon(Icons.local_hospital_outlined, size: 28),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              clinic.name,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (address.isNotEmpty)
              _InfoLine(icon: Icons.location_on_outlined, text: address),
            if (clinic.phone?.isNotEmpty == true)
              _InfoLine(icon: Icons.phone_outlined, text: clinic.phone!),
            const SizedBox(height: AppSpacing.sm),
            const _InfoLine(
              icon: Icons.schedule_outlined,
              text: 'Les disponibilités sont confirmées en temps réel.',
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentSlotsScreen extends StatelessWidget {
  const _AppointmentSlotsScreen({
    required this.clinicId,
    required this.doctorId,
  });

  final String clinicId;
  final String doctorId;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
    builder: (context, state) {
      if (clinicId.isEmpty || doctorId.isEmpty) {
        return _PromptCard(
          icon: Icons.calendar_month_outlined,
          title: 'Choisissez un médecin',
          message: 'Retournez au détail d’une clinique pour continuer.',
          action: 'Voir les cliniques',
          onPressed: () => context.go('/screens/p2'),
        );
      }
      final doctor = _doctorFor(state, doctorId);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (doctor != null)
            _InfoCard(
              title: doctor.fullName,
              subtitle: doctor.speciality,
              icon: Icons.medical_services_outlined,
            ),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_month_outlined),
              title: const Text('Date du rendez-vous'),
              subtitle: Text(_displayDate(state.selectedDate)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () => _chooseDate(context, state.selectedDate),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Créneaux disponibles',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (state.slotsStatus == RequestStatus.loading)
            const _LoadingCard(label: 'Recherche des créneaux…')
          else if (state.slotsStatus == RequestStatus.failure)
            _PromptCard(
              icon: Icons.cloud_off_outlined,
              title: 'Créneaux indisponibles',
              message:
                  state.slotsError ?? 'Impossible de charger les créneaux.',
              action: 'Réessayer',
              onPressed: () => _loadSlots(context, state.selectedDate),
            )
          else if (state.slots.isEmpty)
            const _PromptCard(
              icon: Icons.event_busy_outlined,
              title: 'Aucun créneau disponible',
              message: 'Essayez une autre date.',
            )
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final slot in state.slots)
                  ChoiceChip(
                    label: Text(slot.startTime),
                    avatar: slot.available
                        ? const Icon(Icons.schedule, size: 18)
                        : const Icon(Icons.block, size: 18),
                    selected: false,
                    onSelected: slot.available
                        ? (_) {
                            final doctorName =
                                doctor?.fullName ?? 'Votre médecin';
                            context.go(
                              _location('p5', {
                                'clinicId': clinicId,
                                'clinicName': state.clinic?.name ?? '',
                                'doctorId': doctorId,
                                'doctorName': doctorName,
                                'date': state.selectedDate,
                                'startTime': slot.startTime,
                                'endTime': slot.endTime,
                              }),
                            );
                          }
                        : null,
                  ),
              ],
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Les créneaux sont recalculés par la clinique. Un horaire peut être réservé entre-temps.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    },
  );

  Future<void> _chooseDate(BuildContext context, String currentDate) async {
    final now = DateTime.now();
    final selected = DateTime.tryParse(currentDate) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: selected.isBefore(now) ? now : selected,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year, now.month, now.day + 60),
      helpText: 'Choisir une date',
    );
    if (date == null || !context.mounted) return;
    _loadSlots(
      context,
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}',
    );
  }

  void _loadSlots(BuildContext context, String date) {
    context.read<PatientAppointmentsBloc>().add(
      AppointmentSlotsRequested(
        clinicId: clinicId,
        doctorId: doctorId,
        date: date,
      ),
    );
  }
}

class _AppointmentConfirmationScreen extends StatelessWidget {
  const _AppointmentConfirmationScreen({
    required this.clinicId,
    required this.clinicName,
    required this.doctorId,
    required this.doctorName,
    required this.date,
    required this.startTime,
    required this.endTime,
  });

  final String clinicId;
  final String clinicName;
  final String doctorId;
  final String doctorName;
  final String date;
  final String startTime;
  final String endTime;

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<PatientAppointmentsBloc, PatientAppointmentsState>(
    listenWhen: (previous, current) =>
        previous.bookingStatus != current.bookingStatus &&
        current.bookingStatus == RequestStatus.success,
    listener: (context, state) {
      final appointment = state.createdAppointment;
      if (appointment == null) return;
      context.go(_location('p7', {'appointmentId': appointment.id}));
    },
    builder: (context, state) {
      if (doctorId.isEmpty || date.isEmpty || startTime.isEmpty) {
        return _PromptCard(
          icon: Icons.event_note_outlined,
          title: 'Rendez-vous incomplet',
          message: 'Sélectionnez d’abord un créneau disponible.',
          action: 'Choisir un créneau',
          onPressed: () => context.go(
            _location('p4', {'clinicId': clinicId, 'doctorId': doctorId}),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _InfoCard(
            title: 'Vérifiez votre rendez-vous',
            subtitle: 'Confirmez les informations avant de réserver.',
            icon: Icons.event_available_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: [
                  _InfoLine(
                    icon: Icons.local_hospital_outlined,
                    text: clinicName.isEmpty
                        ? 'Clinique sélectionnée'
                        : clinicName,
                  ),
                  _InfoLine(
                    icon: Icons.medical_services_outlined,
                    text: doctorName,
                  ),
                  _InfoLine(
                    icon: Icons.calendar_month_outlined,
                    text: _displayDate(date),
                  ),
                  _InfoLine(
                    icon: Icons.schedule_outlined,
                    text:
                        '$startTime · ${endTime.isEmpty ? startTime : endTime}',
                  ),
                ],
              ),
            ),
          ),
          if (state.bookingError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            _InlineError(message: state.bookingError!),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: state.bookingStatus == RequestStatus.loading
                ? null
                : () => context.read<PatientAppointmentsBloc>().add(
                    AppointmentBookingRequested(
                      doctorId: doctorId,
                      date: date,
                      startTime: startTime,
                    ),
                  ),
            icon: state.bookingStatus == RequestStatus.loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(
              state.bookingStatus == RequestStatus.loading
                  ? 'Réservation…'
                  : 'Confirmer le rendez-vous',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: () => context.go(
              _location('p4', {'clinicId': clinicId, 'doctorId': doctorId}),
            ),
            child: const Text('Modifier le créneau'),
          ),
        ],
      );
    },
  );
}

class _MyAppointmentsScreen extends StatelessWidget {
  const _MyAppointmentsScreen();

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
    builder: (context, state) {
      if (state.appointmentsStatus == RequestStatus.loading &&
          state.appointments.isEmpty) {
        return const _LoadingCard(label: 'Chargement de vos rendez-vous…');
      }
      if (state.appointmentsStatus == RequestStatus.failure &&
          state.appointments.isEmpty) {
        return _PromptCard(
          icon: Icons.cloud_off_outlined,
          title: 'Rendez-vous indisponibles',
          message:
              state.appointmentsError ??
              'Impossible de charger vos rendez-vous.',
          action: 'Réessayer',
          onPressed: () => context.read<PatientAppointmentsBloc>().add(
            const MyAppointmentsRequested(),
          ),
        );
      }
      if (state.appointments.isEmpty) {
        return _PromptCard(
          icon: Icons.event_busy_outlined,
          title: 'Aucun rendez-vous',
          message: 'Les rendez-vous confirmés apparaîtront ici.',
          action: 'Trouver une clinique',
          onPressed: () => context.go('/screens/p2'),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.appointmentsStatus == RequestStatus.loading)
            const LinearProgressIndicator(),
          if (state.cancellationError != null)
            _InlineError(message: state.cancellationError!),
          for (final appointment in state.appointments)
            Card(
              child: ListTile(
                onTap: appointment.status == 'BOOKED'
                    ? () => context.go(
                        _location('p7', {'appointmentId': appointment.id}),
                      )
                    : null,
                leading: CircleAvatar(
                  child: Icon(
                    appointment.status == 'BOOKED'
                        ? Icons.event_available_outlined
                        : Icons.event_note_outlined,
                  ),
                ),
                title: Text(appointment.doctorName ?? 'Rendez-vous médical'),
                subtitle: Text(
                  '${_displayDate(appointment.date)} · ${appointment.startTime}'
                  '\n${_statusLabel(appointment.status)}',
                ),
                isThreeLine: true,
                trailing: appointment.status == 'BOOKED'
                    ? IconButton(
                        tooltip: 'Annuler le rendez-vous',
                        onPressed:
                            state.cancellationStatus == RequestStatus.loading
                            ? null
                            : () => _confirmCancellation(context, appointment),
                        icon: const Icon(Icons.close),
                      )
                    : const Icon(Icons.chevron_right),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/p2'),
            icon: const Icon(Icons.add),
            label: const Text('Prendre un rendez-vous'),
          ),
        ],
      );
    },
  );

  Future<void> _confirmCancellation(
    BuildContext context,
    ClinicAppointment appointment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler ce rendez-vous ?'),
        content: Text(
          'Votre rendez-vous du ${_displayDate(appointment.date)} '
          'à ${appointment.startTime} sera annulé.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler le rendez-vous'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<PatientAppointmentsBloc>().add(
        AppointmentCancellationRequested(appointment.id),
      );
    }
  }
}

class _AppointmentQrScreen extends StatelessWidget {
  const _AppointmentQrScreen({required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientAppointmentsBloc, PatientAppointmentsState>(
    builder: (context, state) {
      if (appointmentId.isEmpty) {
        return _PromptCard(
          icon: Icons.qr_code_2_outlined,
          title: 'Aucun rendez-vous sélectionné',
          message:
              'Ouvrez un rendez-vous pour afficher son code de présentation.',
          action: 'Mes rendez-vous',
          onPressed: () => context.go('/screens/p6'),
        );
      }
      if (state.qrStatus == RequestStatus.loading || state.qr == null) {
        if (state.qrStatus == RequestStatus.failure) {
          return _PromptCard(
            icon: Icons.qr_code_2_outlined,
            title: 'Code indisponible',
            message: state.qrError ?? 'Impossible de générer le code.',
            action: 'Actualiser le code',
            onPressed: () => context.read<PatientAppointmentsBloc>().add(
              AppointmentQrRequested(appointmentId),
            ),
          );
        }
        return const _LoadingCard(label: 'Génération de votre code…');
      }
      final qr = state.qr!;
      final appointment = qr.appointment;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: [
                  Text(
                    'Présentez ce code à l’accueil',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: QrImageView(
                      data: qr.token,
                      size: 220,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Ce code expire dans ${qr.expiresInMinutes} min.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _InfoLine(
                    icon: Icons.calendar_month_outlined,
                    text:
                        '${_displayDate(appointment.date)} · ${appointment.startTime}',
                  ),
                  _InfoLine(
                    icon: Icons.medical_services_outlined,
                    text: appointment.doctorName ?? 'Rendez-vous confirmé',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: () => context.read<PatientAppointmentsBloc>().add(
              AppointmentQrRequested(appointmentId),
            ),
            icon: const Icon(Icons.refresh),
            label: const Text('Actualiser le code'),
          ),
          TextButton(
            onPressed: () => context.go('/screens/p6'),
            child: const Text('Retour à mes rendez-vous'),
          ),
        ],
      );
    },
  );
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSpacing.sm),
          Text(label),
        ],
      ),
    ),
  );
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onPressed,
  });

  final IconData icon;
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
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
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

class _InfoCard extends StatelessWidget {
  const _InfoCard({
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

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Row(
      children: [
        Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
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

ClinicDoctor? _doctorFor(PatientAppointmentsState state, String doctorId) {
  for (final doctor in state.doctors) {
    if (doctor.id == doctorId) return doctor;
  }
  return null;
}

String _location(String screenId, Map<String, String> parameters) =>
    Uri(path: '/screens/$screenId', queryParameters: parameters).toString();

String _displayDate(String date) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return date.isEmpty ? 'Date à choisir' : date;
  const weekdays = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  return '${weekdays[parsed.weekday - 1]} ${parsed.day} '
      '${months[parsed.month - 1]} ${parsed.year}';
}

String _statusLabel(String status) => switch (status) {
  'BOOKED' => 'Confirmé',
  'CANCELLED' => 'Annulé',
  'DONE' => 'Terminé',
  'NO_SHOW' => 'Absence constatée',
  _ => status,
};
