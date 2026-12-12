import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../bloc/patient_ticket_bloc.dart';
import '../../domain/entities/patient_ticket.dart';

class PatientTicketScreens extends StatefulWidget {
  const PatientTicketScreens({required this.screenId, super.key});

  final String screenId;

  @override
  State<PatientTicketScreens> createState() => _PatientTicketScreensState();
}

class _PatientTicketScreensState extends State<PatientTicketScreens> {
  String? _lastRequest;
  PatientTicketBloc? _ticketBloc;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!const {'p8', 'p9', 'p10', 'p12'}.contains(widget.screenId)) return;
    final clinicId = GoRouterState.of(context).uri.queryParameters['clinicId'];
    final request = '${widget.screenId}|${clinicId ?? ''}';
    if (request == _lastRequest) return;
    _lastRequest = request;
    final bloc = context.read<PatientTicketBloc>();
    _ticketBloc = bloc;
    if (widget.screenId == 'p9') {
      bloc.add(PatientTicketUpdatesStarted(clinicId: clinicId));
    } else {
      bloc.add(const PatientTicketUpdatesStopped());
    }
    bloc.add(PatientTicketRequested(clinicId: clinicId));
  }

  @override
  void dispose() {
    if (widget.screenId == 'p9') {
      _ticketBloc?.add(const PatientTicketUpdatesStopped());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clinicId = GoRouterState.of(context).uri.queryParameters['clinicId'];
    return BlocConsumer<PatientTicketBloc, PatientTicketState>(
      listenWhen: (previous, current) =>
          previous.actionStatus != current.actionStatus &&
          current.actionStatus == PatientTicketStatus.success,
      listener: (context, state) {
        if (widget.screenId == 'p8' && state.ticket != null) {
          context.go(_ticketLocation('p9', clinicId));
        } else if (widget.screenId == 'p12') {
          context.go(_ticketLocation('p8', clinicId));
        }
      },
      builder: (context, state) => switch (widget.screenId) {
        'p8' => _ActivateTicketScreen(clinicId: clinicId, state: state),
        'p9' => _TicketWaitingScreen(
          clinicId: clinicId,
          state: state,
          onCancel: () => context.go(_ticketLocation('p12', clinicId)),
        ),
        'p10' => _TicketCalledScreen(clinicId: clinicId, state: state),
        'p11' => const _TicketCompletedScreen(),
        'p12' => _CancelTicketScreen(
          clinicId: clinicId,
          state: state,
          onCancel: () => context.read<PatientTicketBloc>().add(
            PatientTicketCancellationRequested(clinicId: clinicId),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _ActivateTicketScreen extends StatelessWidget {
  const _ActivateTicketScreen({required this.clinicId, required this.state});

  final String? clinicId;
  final PatientTicketState state;

  @override
  Widget build(BuildContext context) {
    final ticket = state.ticket;
    if (state.requestStatus == PatientTicketStatus.loading && ticket == null) {
      return const _TicketMessage(
        icon: Icons.hourglass_top,
        title: 'Vérification en cours',
        message: 'Nous vérifions si vous avez déjà un ticket actif.',
        loading: true,
      );
    }
    if (state.requestStatus == PatientTicketStatus.failure &&
        ticket == null &&
        state.errorCode != 'NO_ACTIVE_TICKET') {
      return _TicketMessage(
        icon: Icons.cloud_off_outlined,
        title: 'Ticket indisponible',
        message: state.error ?? 'Impossible de vérifier votre ticket.',
        action: 'Réessayer',
        onPressed: () => context.read<PatientTicketBloc>().add(
          PatientTicketRequested(clinicId: clinicId),
        ),
      );
    }
    if (ticket != null) {
      return _TicketCard(
        ticket: ticket,
        title: 'Vous avez déjà un ticket actif',
        action: 'Voir ma position',
        onPressed: () => context.go(_ticketLocation('p9', clinicId)),
      );
    }
    if (clinicId?.isEmpty ?? true) {
      return _TicketMessage(
        icon: Icons.local_hospital_outlined,
        title: 'Choisissez une clinique',
        message:
            'Sélectionnez la clinique où vous souhaitez prendre un ticket.',
        action: 'Voir les cliniques',
        onPressed: () => context.go('/screens/p2?destination=p8'),
      );
    }
    return _TicketMessage(
      icon: Icons.confirmation_number_outlined,
      title: 'Prendre un ticket',
      message:
          'Un ticket vous place dans la file de cette clinique. '
          'La position et l’attente estimée seront actualisées depuis le serveur.',
      action: state.actionStatus == PatientTicketStatus.loading
          ? 'Activation…'
          : 'Activer mon ticket',
      onPressed: state.actionStatus == PatientTicketStatus.loading
          ? null
          : () => context.read<PatientTicketBloc>().add(
              PatientTicketActivationRequested(clinicId!),
            ),
    );
  }
}

class _TicketWaitingScreen extends StatelessWidget {
  const _TicketWaitingScreen({
    required this.clinicId,
    required this.state,
    required this.onCancel,
  });

  final String? clinicId;
  final PatientTicketState state;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final ticket = state.ticket;
    if (state.requestStatus == PatientTicketStatus.loading && ticket == null) {
      return const _TicketMessage(
        icon: Icons.hourglass_top,
        title: 'Chargement du ticket',
        message: 'Nous récupérons votre position dans la file.',
        loading: true,
      );
    }
    if (ticket == null) {
      return _TicketMessage(
        icon: Icons.confirmation_number_outlined,
        title: 'Aucun ticket actif',
        message: state.error ?? 'Activez un ticket pour rejoindre la file.',
        action: 'Prendre un ticket',
        onPressed: () => context.go(_ticketLocation('p8', clinicId)),
      );
    }
    if (ticket.isCalled) {
      return _TicketCard(
        ticket: ticket,
        title: 'C’est à vous !',
        action: 'Voir les instructions',
        onPressed: () => context.go(_ticketLocation('p10', clinicId)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TicketCard(
          ticket: ticket,
          title: 'Votre position dans la file',
          subtitle: 'Environ ${ticket.estimatedWaitMinutes} min d’attente',
        ),
        const SizedBox(height: AppSpacing.sm),
        _TicketWatchStatusMessage(status: state.watchStatus),
        const SizedBox(height: AppSpacing.xs),
        if (state.error != null)
          Text(
            state.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        OutlinedButton(
          onPressed: state.actionStatus == PatientTicketStatus.loading
              ? null
              : onCancel,
          child: const Text('Annuler mon ticket'),
        ),
        TextButton.icon(
          onPressed: () => context.read<PatientTicketBloc>().add(
            PatientTicketRequested(clinicId: clinicId),
          ),
          icon: const Icon(Icons.refresh),
          label: const Text('Actualiser ma position'),
        ),
      ],
    );
  }
}

class _TicketWatchStatusMessage extends StatelessWidget {
  const _TicketWatchStatusMessage({required this.status});

  final PatientTicketWatchStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, message, isError) = switch (status) {
      PatientTicketWatchStatus.inactive => (
        Icons.sync_disabled,
        'Le suivi automatique est arrêté.',
        false,
      ),
      PatientTicketWatchStatus.connecting => (
        Icons.sync,
        'Connexion au suivi automatique…',
        false,
      ),
      PatientTicketWatchStatus.active => (
        Icons.wifi_tethering,
        'Votre position sera actualisée automatiquement.',
        false,
      ),
      PatientTicketWatchStatus.reconnecting => (
        Icons.wifi_off,
        'Connexion instable · nouvelle tentative en cours.',
        true,
      ),
    };
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 18,
            color: isError ? colors.error : colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isError ? colors.error : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketCalledScreen extends StatelessWidget {
  const _TicketCalledScreen({required this.clinicId, required this.state});

  final String? clinicId;
  final PatientTicketState state;

  @override
  Widget build(BuildContext context) {
    final ticket = state.ticket;
    if (ticket == null) {
      return _TicketMessage(
        icon: Icons.confirmation_number_outlined,
        title: 'Aucun ticket actif',
        message: state.error ?? 'Votre ticket appelé n’est plus disponible.',
        action: 'Voir mes tickets',
        onPressed: () => context.go(_ticketLocation('p9', clinicId)),
      );
    }
    if (!ticket.isCalled) {
      return _TicketCard(
        ticket: ticket,
        title: 'Vous êtes dans la file',
        action: 'Voir ma position',
        onPressed: () => context.go(_ticketLocation('p9', clinicId)),
      );
    }
    return _TicketMessage(
      icon: Icons.campaign_outlined,
      title: 'C’est à vous !',
      message:
          'Présentez-vous à l’accueil avec le ticket '
          '${_ticketNumber(ticket)}.',
      action: 'Actualiser le statut',
      onPressed: () => context.read<PatientTicketBloc>().add(
        PatientTicketRequested(clinicId: clinicId),
      ),
    );
  }
}

class _CancelTicketScreen extends StatelessWidget {
  const _CancelTicketScreen({
    required this.clinicId,
    required this.state,
    required this.onCancel,
  });

  final String? clinicId;
  final PatientTicketState state;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    if (state.ticket == null) {
      return _TicketMessage(
        icon: Icons.info_outline,
        title: 'Aucun ticket à annuler',
        message: state.error ?? 'Il n’y a pas de ticket actif.',
        action: 'Retour à mes tickets',
        onPressed: () => context.go(_ticketLocation('p8', clinicId)),
      );
    }
    return _TicketMessage(
      icon: Icons.warning_amber_outlined,
      title: 'Annuler votre ticket ?',
      message:
          'Votre place dans la file sera libérée. Cette action ne peut pas '
          'être annulée.',
      action: state.actionStatus == PatientTicketStatus.loading
          ? 'Annulation…'
          : 'Confirmer l’annulation',
      onPressed: state.actionStatus == PatientTicketStatus.loading
          ? null
          : onCancel,
      secondaryAction: 'Garder mon ticket',
      onSecondaryPressed: () => context.go(_ticketLocation('p9', clinicId)),
      error: state.error,
    );
  }
}

class _TicketCompletedScreen extends StatelessWidget {
  const _TicketCompletedScreen();

  @override
  Widget build(BuildContext context) => _TicketMessage(
    icon: Icons.check_circle_outline,
    title: 'Votre visite est terminée',
    message: 'Merci. Vous pouvez revenir à l’accueil patient.',
    action: 'Retour à l’accueil',
    onPressed: () => context.go('/screens/p1'),
  );
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.ticket,
    required this.title,
    this.subtitle,
    this.action,
    this.onPressed,
  });

  final PatientTicket ticket;
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _ticketNumber(ticket),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            subtitle ??
                '${ticket.position}e dans la file · '
                    '${ticket.ahead} personne(s) avant vous',
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: onPressed, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

class _TicketMessage extends StatelessWidget {
  const _TicketMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onPressed,
    this.secondaryAction,
    this.onSecondaryPressed,
    this.error,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onPressed;
  final String? secondaryAction;
  final VoidCallback? onSecondaryPressed;
  final String? error;
  final bool loading;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          if (loading)
            const CircularProgressIndicator()
          else
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(message, textAlign: TextAlign.center),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton(onPressed: onPressed, child: Text(action!)),
          ],
          if (secondaryAction != null)
            TextButton(
              onPressed: onSecondaryPressed,
              child: Text(secondaryAction!),
            ),
        ],
      ),
    ),
  );
}

String _ticketNumber(PatientTicket ticket) => ticket.number > 0
    ? 'Q-${ticket.number.toString().padLeft(3, '0')}'
    : 'Ticket actif';

String _ticketLocation(String screenId, String? clinicId) {
  if (clinicId == null || clinicId.isEmpty) return '/screens/$screenId';
  return Uri(
    path: '/screens/$screenId',
    queryParameters: {'clinicId': clinicId},
  ).toString();
}
