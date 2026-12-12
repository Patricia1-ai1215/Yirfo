import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../domain/entities/doctor_entities.dart';
import '../bloc/doctor_bloc.dart';

class DoctorScreens extends StatefulWidget {
  const DoctorScreens({required this.screenId, super.key});

  final String screenId;

  @override
  State<DoctorScreens> createState() => _DoctorScreensState();
}

class _DoctorScreensState extends State<DoctorScreens> {
  String? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final request = widget.screenId;
    if (request == _lastRequest) return;
    _lastRequest = request;
    if (request == 'd1' ||
        request == 'd2' ||
        request == 'd3' ||
        request == 'd4') {
      context.read<DoctorBloc>().add(const DoctorTodayRequested());
    } else if (request == 'd5') {
      context.read<DoctorBloc>().add(const DoctorHistoryRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    return switch (widget.screenId) {
      'd1' => const _DoctorTodayScreen(),
      'd2' => _DoctorPatientDetailScreen(
        item: DoctorDayItem(
          type: uri.queryParameters['type'] ?? 'APPOINTMENT',
          id: uri.queryParameters['id'] ?? '',
          patientName: uri.queryParameters['name'] ?? 'Patient',
          source: uri.queryParameters['source'] ?? '',
          status: uri.queryParameters['status'] ?? '',
          time: uri.queryParameters['time'],
          number: int.tryParse(uri.queryParameters['number'] ?? ''),
        ),
      ),
      'd3' => const _DoctorDaySummaryScreen(),
      'd4' => const _DoctorSelectionScreen(),
      'd5' => const _DoctorHistoryScreen(),
      _ => const SizedBox.shrink(),
    };
  }
}

class _DoctorTodayScreen extends StatelessWidget {
  const _DoctorTodayScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<DoctorBloc, DoctorState>(
    builder: (context, state) {
      final day = state.day;
      if (state.todayStatus == DoctorRequestStatus.loading && day == null) {
        return const _DoctorLoading();
      }
      if (state.todayStatus == DoctorRequestStatus.failure && day == null) {
        return _DoctorMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Liste indisponible',
          message: state.error ?? 'Impossible de charger votre journée.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<DoctorBloc>().add(const DoctorTodayRequested()),
        );
      }
      if (day == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.todayStatus == DoctorRequestStatus.loading)
            const LinearProgressIndicator(),
          _DoctorMetrics(summary: day.summary),
          const SizedBox(height: AppSpacing.sm),
          if (state.actionError != null)
            _DoctorInlineError(message: state.actionError!),
          if (state.undoError != null)
            _DoctorInlineError(message: state.undoError!),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Patients du jour',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: () => context.read<DoctorBloc>().add(
                  const DoctorTodayRequested(),
                ),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (day.items.isEmpty)
            const _DoctorMessage(
              icon: Icons.event_available_outlined,
              title: 'Journée libre',
              message: 'Aucun rendez-vous ni patient appelé pour le moment.',
            )
          else
            for (final item in day.items) _DoctorDayTile(item: item),
          if (state.lastBatchId != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.undo),
                title: Text('${state.lastUpdated} mise(s) à jour'),
                subtitle: const Text(
                  'Annulation disponible pendant 60 secondes.',
                ),
                trailing: TextButton(
                  onPressed: state.undoStatus == DoctorRequestStatus.loading
                      ? null
                      : () => context.read<DoctorBloc>().add(
                          DoctorBatchUndoRequested(state.lastBatchId!),
                        ),
                  child: const Text('Annuler'),
                ),
              ),
            ),
          ],
          if (state.undoError != null)
            _DoctorInlineError(message: state.undoError!),
        ],
      );
    },
  );
}

class _DoctorDayTile extends StatelessWidget {
  const _DoctorDayTile({required this.item});
  final DoctorDayItem item;

  @override
  Widget build(BuildContext context) {
    final detail = item.time != null
        ? item.time!
        : item.number != null
        ? 'Ticket de file · Q-${item.number!.toString().padLeft(3, '0')}'
        : 'Patient de la file';
    final canOpen =
        item.status == 'BOOKED' ||
        item.status == 'WAITING' ||
        item.status == 'CALLED';
    return Card(
      child: ListTile(
        onTap: canOpen
            ? () => context.go(
                Uri(
                  path: '/screens/d2',
                  queryParameters: {
                    'id': item.id,
                    'type': item.type,
                    'name': item.patientName,
                    'source': item.source,
                    'status': item.status,
                    if (item.time != null) 'time': item.time!,
                    if (item.number != null) 'number': '${item.number}',
                  },
                ).toString(),
              )
            : null,
        leading: CircleAvatar(
          child: Icon(
            item.type == 'TICKET'
                ? Icons.confirmation_number_outlined
                : Icons.person_outline,
          ),
        ),
        title: Text(item.patientName),
        subtitle: Text('$detail · ${_doctorStatus(item.status)}'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _DoctorPatientDetailScreen extends StatelessWidget {
  const _DoctorPatientDetailScreen({required this.item});
  final DoctorDayItem item;

  @override
  Widget build(BuildContext context) => BlocConsumer<DoctorBloc, DoctorState>(
    listenWhen: (previous, current) =>
        previous.actionStatus != current.actionStatus &&
        current.actionStatus == DoctorRequestStatus.success,
    listener: (context, state) {
      if (state.lastFailed > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.actionError ?? 'Action incomplète.')),
        );
      } else {
        context.go('/screens/d1');
      }
    },
    builder: (context, state) {
      final isAppointment = item.type == 'APPOINTMENT';
      final canFinish =
          item.status == 'BOOKED' ||
          (item.type == 'TICKET' && item.status == 'CALLED');
      final canMarkAbsent = isAppointment && item.status == 'BOOKED';
      if (item.id.isEmpty) {
        return _DoctorMessage(
          icon: Icons.person_search_outlined,
          title: 'Patient introuvable',
          message:
              'Retournez à votre liste du jour et sélectionnez un patient.',
          action: 'Liste du jour',
          onPressed: () => context.go('/screens/d1'),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 32,
                    child: Icon(
                      isAppointment
                          ? Icons.event_note_outlined
                          : Icons.confirmation_number_outlined,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    item.patientName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _DoctorInfoLine(
                    icon: Icons.badge_outlined,
                    label: 'Type',
                    value: isAppointment ? 'Rendez-vous' : 'Ticket de file',
                  ),
                  if (item.time != null)
                    _DoctorInfoLine(
                      icon: Icons.schedule_outlined,
                      label: 'Horaire',
                      value: item.time!,
                    ),
                  if (item.number != null)
                    _DoctorInfoLine(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Numéro',
                      value: 'Q-${item.number!.toString().padLeft(3, '0')}',
                    ),
                  _DoctorInfoLine(
                    icon: Icons.info_outline,
                    label: 'Statut',
                    value: _doctorStatus(item.status),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Seules les informations nécessaires à la visite sont affichées.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (state.actionError != null)
            _DoctorInlineError(message: state.actionError!),
          const SizedBox(height: AppSpacing.md),
          if (canFinish)
            FilledButton.icon(
              onPressed: state.actionStatus == DoctorRequestStatus.loading
                  ? null
                  : () => _updateStatus(context, 'DONE'),
              icon: state.actionStatus == DoctorRequestStatus.loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: const Text('Marquer comme terminé'),
            ),
          if (canMarkAbsent) ...[
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: state.actionStatus == DoctorRequestStatus.loading
                  ? null
                  : () => _updateStatus(context, 'NO_SHOW'),
              icon: const Icon(Icons.event_busy_outlined),
              label: const Text('Patient absent'),
            ),
          ],
          if (!canFinish && !canMarkAbsent)
            const _DoctorMessage(
              icon: Icons.check_circle_outline,
              title: 'Visite déjà clôturée',
              message: 'Aucune action supplémentaire n’est disponible.',
            ),
        ],
      );
    },
  );

  void _updateStatus(BuildContext context, String status) {
    context.read<DoctorBloc>().add(
      DoctorStatusesSubmitted([
        DoctorStatusChange(type: item.type, id: item.id, status: status),
      ]),
    );
  }
}

class _DoctorDaySummaryScreen extends StatelessWidget {
  const _DoctorDaySummaryScreen();

  @override
  Widget build(BuildContext context) => BlocBuilder<DoctorBloc, DoctorState>(
    builder: (context, state) {
      final day = state.day;
      if (day == null && state.todayStatus == DoctorRequestStatus.loading) {
        return const _DoctorLoading();
      }
      if (day == null) {
        return _DoctorMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Récapitulatif indisponible',
          message: state.error ?? 'Impossible de charger le récapitulatif.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<DoctorBloc>().add(const DoctorTodayRequested()),
        );
      }
      final isComplete = day.summary.toSee == 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DoctorMessage(
            icon: isComplete
                ? Icons.task_alt_outlined
                : Icons.pending_actions_outlined,
            title: isComplete ? 'Journée terminée' : 'Journée en cours',
            message: isComplete
                ? 'Tous les patients de la file ont été traités.'
                : 'Il reste ${day.summary.toSee} patient(s) à recevoir.',
          ),
          const SizedBox(height: AppSpacing.sm),
          _DoctorMetrics(summary: day.summary),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () => context.go('/screens/d1'),
            child: const Text('Retour à la liste du jour'),
          ),
        ],
      );
    },
  );
}

class _DoctorSelectionScreen extends StatefulWidget {
  const _DoctorSelectionScreen();

  @override
  State<_DoctorSelectionScreen> createState() => _DoctorSelectionScreenState();
}

class _DoctorSelectionScreenState extends State<_DoctorSelectionScreen> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) => BlocBuilder<DoctorBloc, DoctorState>(
    builder: (context, state) {
      final items = state.day?.items ?? const <DoctorDayItem>[];
      final eligible = items
          .where(
            (item) =>
                item.status == 'BOOKED' ||
                (item.type == 'TICKET' && item.status == 'CALLED'),
          )
          .toList(growable: false);
      final selectedItems = eligible
          .where((item) => _selected.contains(item.selectionKey))
          .toList(growable: false);
      if (state.day == null &&
          state.todayStatus == DoctorRequestStatus.loading) {
        return const _DoctorLoading();
      }
      if (state.day == null) {
        return _DoctorMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Liste indisponible',
          message: state.error ?? 'Impossible de charger votre journée.',
          action: 'Réessayer',
          onPressed: () =>
              context.read<DoctorBloc>().add(const DoctorTodayRequested()),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _DoctorInfoCard(
            title: 'Mode sélection',
            subtitle:
                'Sélectionnez plusieurs patients pour clôturer leurs visites.',
            icon: Icons.checklist_outlined,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in eligible)
            Card(
              child: CheckboxListTile(
                value: _selected.contains(item.selectionKey),
                onChanged: (selected) => setState(() {
                  if (selected == true) {
                    _selected.add(item.selectionKey);
                  } else {
                    _selected.remove(item.selectionKey);
                  }
                }),
                secondary: Icon(
                  item.type == 'TICKET'
                      ? Icons.confirmation_number_outlined
                      : Icons.person_outline,
                ),
                title: Text(item.patientName),
                subtitle: Text(
                  item.time ??
                      'Ticket Q-${item.number?.toString().padLeft(3, '0') ?? '---'}',
                ),
              ),
            ),
          if (eligible.isEmpty)
            const _DoctorMessage(
              icon: Icons.task_alt_outlined,
              title: 'Rien à sélectionner',
              message: 'Tous les rendez-vous et tickets sont déjà clôturés.',
            ),
          if (state.actionError != null)
            _DoctorInlineError(message: state.actionError!),
          if (state.lastBatchId != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('Dernière action annulable'),
                trailing: TextButton(
                  onPressed: () => context.read<DoctorBloc>().add(
                    DoctorBatchUndoRequested(state.lastBatchId!),
                  ),
                  child: const Text('Annuler'),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed:
                selectedItems.isEmpty ||
                    state.actionStatus == DoctorRequestStatus.loading
                ? null
                : () => _submit(context, selectedItems, 'DONE'),
            icon: state.actionStatus == DoctorRequestStatus.loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text('Terminer ${selectedItems.length} visite(s)'),
          ),
          if (selectedItems.isNotEmpty &&
              selectedItems.every((item) => item.type == 'APPOINTMENT')) ...[
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton(
              onPressed: state.actionStatus == DoctorRequestStatus.loading
                  ? null
                  : () => _submit(context, selectedItems, 'NO_SHOW'),
              child: const Text('Marquer comme absents'),
            ),
          ],
        ],
      );
    },
  );

  void _submit(BuildContext context, List<DoctorDayItem> items, String status) {
    context.read<DoctorBloc>().add(
      DoctorStatusesSubmitted([
        for (final item in items)
          DoctorStatusChange(type: item.type, id: item.id, status: status),
      ]),
    );
    setState(_selected.clear);
  }
}

class _DoctorHistoryScreen extends StatefulWidget {
  const _DoctorHistoryScreen();

  @override
  State<_DoctorHistoryScreen> createState() => _DoctorHistoryScreenState();
}

class _DoctorHistoryScreenState extends State<_DoctorHistoryScreen> {
  String _range = '30';

  @override
  Widget build(BuildContext context) => BlocBuilder<DoctorBloc, DoctorState>(
    builder: (context, state) {
      final history = state.history;
      if (history == null &&
          state.historyStatus == DoctorRequestStatus.loading) {
        return const _DoctorLoading();
      }
      if (history == null &&
          state.historyStatus == DoctorRequestStatus.failure) {
        return _DoctorMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Historique indisponible',
          message: state.historyError ?? 'Impossible de charger l’historique.',
          action: 'Réessayer',
          onPressed: () => context.read<DoctorBloc>().add(
            DoctorHistoryRequested(range: _range),
          ),
        );
      }
      if (history == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _range,
            decoration: const InputDecoration(
              labelText: 'Période',
              prefixIcon: Icon(Icons.date_range_outlined),
            ),
            items: const [
              DropdownMenuItem(value: '7', child: Text('7 derniers jours')),
              DropdownMenuItem(value: '30', child: Text('30 derniers jours')),
              DropdownMenuItem(value: 'month', child: Text('Ce mois-ci')),
            ],
            onChanged: (range) {
              if (range == null) return;
              setState(() => _range = range);
              context.read<DoctorBloc>().add(
                DoctorHistoryRequested(range: range),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _DoctorMetric(
                  label: 'Consultations',
                  value: '${history.summary.seen}',
                  icon: Icons.health_and_safety_outlined,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _DoctorMetric(
                  label: 'Absences',
                  value: '${history.summary.noShows}',
                  icon: Icons.event_busy_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _DoctorInfoCard(
            title: 'Moyenne : ${history.summary.averagePerDay} par jour',
            subtitle:
                '${_displayDate(history.summary.from)} – ${_displayDate(history.summary.to)}',
            icon: Icons.insights_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (state.historyStatus == DoctorRequestStatus.loading)
            const LinearProgressIndicator(),
          if (history.items.isEmpty)
            const _DoctorMessage(
              icon: Icons.history,
              title: 'Aucune consultation passée',
              message: 'Les visites terminées apparaîtront ici.',
            )
          else
            for (final item in history.items)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(item.patientName),
                  subtitle: Text(
                    '${_displayDate(item.date)}'
                    '${item.time == null ? '' : ' · ${item.time}'}',
                  ),
                  trailing: Text(_doctorStatus(item.status)),
                ),
              ),
        ],
      );
    },
  );
}

class _DoctorMetrics extends StatelessWidget {
  const _DoctorMetrics({required this.summary});
  final DoctorDaySummary summary;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _DoctorMetric(
          label: 'À recevoir',
          value: '${summary.toSee}',
          icon: Icons.hourglass_top_outlined,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: _DoctorMetric(
          label: 'Terminés',
          value: '${summary.seen}',
          icon: Icons.task_alt_outlined,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: _DoctorMetric(
          label: 'Absents',
          value: '${summary.absent}',
          icon: Icons.event_busy_outlined,
        ),
      ),
    ],
  );
}

class _DoctorMetric extends StatelessWidget {
  const _DoctorMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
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

class _DoctorInfoCard extends StatelessWidget {
  const _DoctorInfoCard({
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

class _DoctorInfoLine extends StatelessWidget {
  const _DoctorInfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

class _DoctorLoading extends StatelessWidget {
  const _DoctorLoading();
  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}

class _DoctorMessage extends StatelessWidget {
  const _DoctorMessage({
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

class _DoctorInlineError extends StatelessWidget {
  const _DoctorInlineError({required this.message});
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

String _doctorStatus(String status) => switch (status) {
  'BOOKED' => 'Confirmé',
  'WAITING' => 'En attente',
  'CALLED' => 'Appelé',
  'DONE' => 'Terminé',
  'NO_SHOW' || 'ABSENT' => 'Absent',
  'CANCELLED' => 'Annulé',
  _ => status,
};

String _displayDate(String date) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return date;
  return '${parsed.day.toString().padLeft(2, '0')}/'
      '${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
}
