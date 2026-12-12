import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/reception_entities.dart';
import '../bloc/reception_bloc.dart';

class ReceptionScreens extends StatefulWidget {
  const ReceptionScreens({required this.screenId, super.key});

  final String screenId;

  @override
  State<ReceptionScreens> createState() => _ReceptionScreensState();
}

class _ReceptionScreensState extends State<ReceptionScreens> {
  String? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authState = context.read<AuthBloc>().state;
    final clinicId = authState is Authenticated
        ? authState.user.clinicId ?? ''
        : '';
    final request = '${widget.screenId}|$clinicId';
    if (request == _lastRequest) return;
    _lastRequest = request;
    if (clinicId.isEmpty) return;
    if (widget.screenId == 'r1' ||
        widget.screenId == 'r4' ||
        widget.screenId == 'r5' ||
        widget.screenId == 'r6') {
      context.read<ReceptionBloc>().add(ReceptionQueueRequested(clinicId));
    } else if (widget.screenId == 'r3') {
      context.read<ReceptionBloc>().add(ReceptionArrivalsRequested(clinicId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final clinicId = authState is Authenticated
        ? authState.user.clinicId ?? ''
        : '';
    if (clinicId.isEmpty) {
      return const _ReceptionMessage(
        icon: Icons.domain_disabled_outlined,
        title: 'Clinique non associée',
        message:
            'Ce compte de réception n’est pas rattaché à une clinique active.',
      );
    }
    return switch (widget.screenId) {
      'r1' => _ReceptionQueueScreen(clinicId: clinicId),
      'r2' => _WalkInScreen(clinicId: clinicId),
      'r3' => _ReceptionArrivalsScreen(clinicId: clinicId),
      'r4' => _QueuePauseScreen(clinicId: clinicId),
      'r5' => const _WaitingRoomScreen(),
      'r6' => _QueuePauseScreen(clinicId: clinicId),
      _ => const SizedBox.shrink(),
    };
  }
}

class _WaitingRoomScreen extends StatelessWidget {
  const _WaitingRoomScreen();

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ReceptionBloc, ReceptionState>(
    builder: (context, state) {
      final queue = state.queue;
      if (queue == null &&
          state.queueStatus == ReceptionRequestStatus.loading) {
        return const _ReceptionLoading(label: 'Mise à jour de la file…');
      }
      if (queue == null &&
          state.queueStatus == ReceptionRequestStatus.failure) {
        return _ReceptionMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Écran de salle indisponible',
          message: state.queueError ?? 'Impossible de charger la file.',
        );
      }
      if (queue == null) return const SizedBox.shrink();
      final called = queue.called;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  Text(
                    'NUMÉROS APPELÉS',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (called.isEmpty)
                    const Text(
                      'Aucun patient appelé pour le moment.',
                      textAlign: TextAlign.center,
                    )
                  else
                    for (final entry in called.take(3))
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xxs,
                        ),
                        child: Text(
                          entry.displayNumber,
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Veuillez vous présenter au guichet indiqué.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          if (queue.stats.queuePaused)
            const _ReceptionMessage(
              icon: Icons.pause_circle_outline,
              title: 'File en pause',
              message:
                  'Les appels reprendront lorsque la réception réactivera la file.',
            ),
          TextButton.icon(
            onPressed: () {
              final authState = context.read<AuthBloc>().state;
              final clinicId = authState is Authenticated
                  ? authState.user.clinicId ?? ''
                  : '';
              if (clinicId.isNotEmpty) {
                context.read<ReceptionBloc>().add(
                  ReceptionQueueRequested(clinicId),
                );
              }
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Actualiser'),
          ),
        ],
      );
    },
  );
}

class _ReceptionQueueScreen extends StatefulWidget {
  const _ReceptionQueueScreen({required this.clinicId});
  final String clinicId;

  @override
  State<_ReceptionQueueScreen> createState() => _ReceptionQueueScreenState();
}

class _ReceptionQueueScreenState extends State<_ReceptionQueueScreen> {
  String _doctorId = '';

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ReceptionBloc, ReceptionState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == ReceptionRequestStatus.success,
    listener: (context, state) {
      if (state.actionMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.actionMessage!)));
      }
    },
    builder: (context, state) {
      final queue = state.queue;
      if (queue == null &&
          state.queueStatus == ReceptionRequestStatus.loading) {
        return const _ReceptionLoading(label: 'Chargement de la file…');
      }
      if (queue == null &&
          state.queueStatus == ReceptionRequestStatus.failure) {
        return _ReceptionMessage(
          icon: Icons.cloud_off_outlined,
          title: 'File indisponible',
          message: state.queueError ?? 'Impossible de charger la file.',
          action: 'Réessayer',
          onPressed: () => context.read<ReceptionBloc>().add(
            ReceptionQueueRequested(widget.clinicId),
          ),
        );
      }
      if (queue == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.queueStatus == ReceptionRequestStatus.loading)
            const LinearProgressIndicator(),
          _ReceptionMetrics(stats: queue.stats),
          if (queue.stats.queuePaused)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.pause_circle_outline),
                title: const Text('File en pause'),
                subtitle: Text(
                  queue.stats.pausedReason ??
                      'La réception a suspendu les appels.',
                ),
                trailing: TextButton(
                  onPressed: () => context.go('/screens/r4'),
                  child: const Text('Gérer'),
                ),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(
                'Attente maximale : ${queue.stats.longestWaitingMinutes} min',
              ),
              subtitle: Text(
                'Consultation moyenne : ${queue.stats.avgConsultationMinutes} min',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          DropdownButtonFormField<String>(
            initialValue: _doctorId,
            decoration: const InputDecoration(
              labelText: 'Médecin à appeler',
              prefixIcon: Icon(Icons.medical_services_outlined),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Affectation automatique'),
              ),
              for (final doctor in queue.doctors)
                DropdownMenuItem(value: doctor.id, child: Text(doctor.name)),
            ],
            onChanged: (value) => setState(() => _doctorId = value ?? ''),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (state.actionError != null)
            _ReceptionInlineError(message: state.actionError!),
          FilledButton.icon(
            onPressed:
                queue.stats.queuePaused ||
                    queue.waiting.isEmpty ||
                    state.actionStatus == ReceptionRequestStatus.loading
                ? null
                : () => context.read<ReceptionBloc>().add(
                    ReceptionCallNextRequested(
                      clinicId: widget.clinicId,
                      doctorId: _doctorId.isEmpty ? null : _doctorId,
                    ),
                  ),
            icon: state.actionStatus == ReceptionRequestStatus.loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.campaign_outlined),
            label: const Text('Appeler le suivant'),
          ),
          const SizedBox(height: AppSpacing.md),
          _ReceptionSectionTitle(
            title: 'En consultation',
            count: queue.called.length,
          ),
          if (queue.called.isEmpty)
            const _ReceptionEmptyInline(
              message: 'Aucun patient en consultation.',
            )
          else
            for (final entry in queue.called)
              _QueueEntryTile(entry: entry, called: true),
          const SizedBox(height: AppSpacing.sm),
          _ReceptionSectionTitle(
            title: 'En attente',
            count: queue.waiting.length,
          ),
          if (queue.waiting.isEmpty)
            const _ReceptionEmptyInline(
              message: 'Aucun patient n’attend actuellement.',
            )
          else
            for (final entry in queue.waiting)
              _QueueEntryTile(entry: entry, called: false),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton.icon(
            onPressed: () => context.go('/screens/r2'),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Créer un ticket au guichet'),
          ),
        ],
      );
    },
  );
}

class _QueueEntryTile extends StatelessWidget {
  const _QueueEntryTile({required this.entry, required this.called});
  final ReceptionQueueEntry entry;
  final bool called;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: called
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).colorScheme.secondaryContainer,
        child: Text(
          entry.displayNumber.substring(2),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(entry.patientName),
      subtitle: Text(
        [
          called ? 'Appelé' : 'Attente · ${entry.waitingMinutes} min',
          if (entry.doctorName != null) entry.doctorName!,
          if (entry.source == 'DESK') 'Ticket guichet',
        ].join(' · '),
      ),
      trailing: Icon(
        called ? Icons.campaign_outlined : Icons.hourglass_top_outlined,
      ),
    ),
  );
}

class _WalkInScreen extends StatefulWidget {
  const _WalkInScreen({required this.clinicId});
  final String clinicId;

  @override
  State<_WalkInScreen> createState() => _WalkInScreenState();
}

class _WalkInScreenState extends State<_WalkInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ReceptionBloc, ReceptionState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == ReceptionRequestStatus.success &&
        current.lastAction == 'walkIn',
    listener: (context, state) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(state.actionMessage ?? 'Ticket créé.')),
      );
      context.go('/screens/r1');
    },
    builder: (context, state) => Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _ReceptionMessage(
            icon: Icons.confirmation_number_outlined,
            title: 'Nouveau ticket guichet',
            message:
                'Pour une personne sans smartphone, créez un ticket à son nom. Le numéro est attribué par la file.',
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
                ? 'Saisissez au moins deux caractères.'
                : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Téléphone (facultatif)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (value) {
              final phone = value?.trim() ?? '';
              if (phone.isNotEmpty && phone.length < 8) {
                return 'Saisissez un numéro valide ou laissez vide.';
              }
              return null;
            },
          ),
          if (state.actionError != null)
            _ReceptionInlineError(message: state.actionError!),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: state.actionStatus == ReceptionRequestStatus.loading
                ? null
                : _submit,
            icon: state.actionStatus == ReceptionRequestStatus.loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_circle_outline),
            label: const Text('Créer le ticket'),
          ),
          TextButton(
            onPressed: () => context.go('/screens/r1'),
            child: const Text('Retour à la file'),
          ),
        ],
      ),
    ),
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<ReceptionBloc>().add(
      ReceptionWalkInRequested(
        clinicId: widget.clinicId,
        fullName: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      ),
    );
  }
}

class _ReceptionArrivalsScreen extends StatefulWidget {
  const _ReceptionArrivalsScreen({required this.clinicId});
  final String clinicId;

  @override
  State<_ReceptionArrivalsScreen> createState() =>
      _ReceptionArrivalsScreenState();
}

class _ReceptionArrivalsScreenState extends State<_ReceptionArrivalsScreen> {
  final _tokenController = TextEditingController();

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ReceptionBloc, ReceptionState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == ReceptionRequestStatus.success &&
        current.lastAction == 'qrCheckIn',
    listener: (context, state) {
      _tokenController.clear();
      setState(() {});
    },
    builder: (context, state) {
      if (state.arrivalsStatus == ReceptionRequestStatus.loading &&
          state.arrivals.isEmpty) {
        return const _ReceptionLoading(label: 'Chargement des arrivées…');
      }
      if (state.arrivalsStatus == ReceptionRequestStatus.failure &&
          state.arrivals.isEmpty) {
        return _ReceptionMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Arrivées indisponibles',
          message:
              state.arrivalsError ?? 'Impossible de charger les rendez-vous.',
          action: 'Réessayer',
          onPressed: () => context.read<ReceptionBloc>().add(
            ReceptionArrivalsRequested(widget.clinicId),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _ReceptionMessage(
            icon: Icons.qr_code_scanner_outlined,
            title: 'Arrivées du jour',
            message:
                'Confirmez un rendez-vous ou saisissez le code temporaire affiché par le patient.',
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _tokenController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Jeton QR',
              hintText: 'Saisie manuelle du code QR sécurisé',
              prefixIcon: Icon(Icons.qr_code_2_outlined),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (state.actionError != null)
            _ReceptionInlineError(message: state.actionError!),
          FilledButton.icon(
            onPressed:
                state.actionStatus == ReceptionRequestStatus.loading ||
                    _tokenController.text.trim().isEmpty
                ? null
                : () {
                    context.read<ReceptionBloc>().add(
                      ReceptionQrCheckInRequested(
                        clinicId: widget.clinicId,
                        token: _tokenController.text.trim(),
                      ),
                    );
                  },
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Valider le code'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Rendez-vous d’aujourd’hui',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: () => context.read<ReceptionBloc>().add(
                  ReceptionArrivalsRequested(widget.clinicId),
                ),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (state.arrivals.isEmpty)
            const _ReceptionEmptyInline(
              message: 'Aucun rendez-vous prévu aujourd’hui.',
            )
          else
            for (final appointment in state.arrivals)
              _ArrivalTile(
                appointment: appointment,
                clinicId: widget.clinicId,
                actionLoading:
                    state.actionStatus == ReceptionRequestStatus.loading,
              ),
        ],
      );
    },
  );
}

class _ArrivalTile extends StatelessWidget {
  const _ArrivalTile({
    required this.appointment,
    required this.clinicId,
    required this.actionLoading,
  });

  final ReceptionAppointment appointment;
  final String clinicId;
  final bool actionLoading;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(
        child: Icon(
          appointment.checkedIn
              ? Icons.check_circle_outline
              : Icons.event_available_outlined,
        ),
      ),
      title: Text(appointment.patientName),
      subtitle: Text(
        '${appointment.startTime} · ${appointment.doctorName ?? 'Médecin'}'
        '${appointment.checkedIn ? ' · Arrivée confirmée' : ''}',
      ),
      trailing: appointment.checkedIn || appointment.status != 'BOOKED'
          ? const Icon(Icons.check_circle, color: Colors.green)
          : TextButton(
              onPressed: actionLoading
                  ? null
                  : () => context.read<ReceptionBloc>().add(
                      ReceptionAppointmentCheckInRequested(
                        clinicId: clinicId,
                        appointmentId: appointment.id,
                      ),
                    ),
              child: const Text('Confirmer'),
            ),
    ),
  );
}

class _QueuePauseScreen extends StatefulWidget {
  const _QueuePauseScreen({required this.clinicId});
  final String clinicId;

  @override
  State<_QueuePauseScreen> createState() => _QueuePauseScreenState();
}

class _QueuePauseScreenState extends State<_QueuePauseScreen> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ReceptionBloc, ReceptionState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == ReceptionRequestStatus.success &&
        current.lastAction == 'pause',
    listener: (context, state) {
      if (state.actionMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.actionMessage!)));
      }
    },
    builder: (context, state) {
      final paused = state.queue?.stats.queuePaused ?? false;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReceptionMessage(
            icon: paused
                ? Icons.pause_circle_outline
                : Icons.play_circle_outline,
            title: paused ? 'File actuellement en pause' : 'File active',
            message: paused
                ? state.queue?.stats.pausedReason ??
                      'Les nouveaux patients ne seront pas appelés.'
                : 'Vous pouvez suspendre temporairement les appels en cas d’imprévu.',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!paused)
            TextField(
              controller: _reasonController,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Motif de la pause',
                hintText: 'Ex. interruption temporaire du service',
                prefixIcon: Icon(Icons.edit_note_outlined),
              ),
            ),
          if (state.actionError != null)
            _ReceptionInlineError(message: state.actionError!),
          FilledButton.icon(
            onPressed: state.actionStatus == ReceptionRequestStatus.loading
                ? null
                : () {
                    if (!paused && _reasonController.text.trim().length < 2) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Indiquez un motif de deux caractères minimum.',
                          ),
                        ),
                      );
                      return;
                    }
                    context.read<ReceptionBloc>().add(
                      ReceptionQueuePauseRequested(
                        clinicId: widget.clinicId,
                        paused: !paused,
                        reason: paused ? null : _reasonController.text.trim(),
                      ),
                    );
                  },
            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            label: Text(
              paused ? 'Reprendre la file' : 'Mettre la file en pause',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton(
            onPressed: () => context.go('/screens/r1'),
            child: const Text('Retour à la file'),
          ),
        ],
      );
    },
  );
}

class _ReceptionMetrics extends StatelessWidget {
  const _ReceptionMetrics({required this.stats});
  final ReceptionQueueStats stats;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _ReceptionMetric(
          value: '${stats.waiting}',
          label: 'En attente',
          icon: Icons.hourglass_top_outlined,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: _ReceptionMetric(
          value: '${stats.inProgress}',
          label: 'Appelés',
          icon: Icons.campaign_outlined,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: _ReceptionMetric(
          value: '${stats.doneToday}',
          label: 'Terminés',
          icon: Icons.task_alt_outlined,
        ),
      ),
    ],
  );
}

class _ReceptionMetric extends StatelessWidget {
  const _ReceptionMetric({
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
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    ),
  );
}

class _ReceptionSectionTitle extends StatelessWidget {
  const _ReceptionSectionTitle({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Text('$count'),
      ],
    ),
  );
}

class _ReceptionEmptyInline extends StatelessWidget {
  const _ReceptionEmptyInline({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Text(
      message,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _ReceptionLoading extends StatelessWidget {
  const _ReceptionLoading({required this.label});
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

class _ReceptionMessage extends StatelessWidget {
  const _ReceptionMessage({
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

class _ReceptionInlineError extends StatelessWidget {
  const _ReceptionInlineError({required this.message});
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
