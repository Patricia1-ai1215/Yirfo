import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/ui/app_material.dart';
import '../../domain/entities/clinic.dart';
import '../bloc/clinics_bloc.dart';

class ClinicsDirectory extends StatelessWidget {
  const ClinicsDirectory({this.destination = 'p3', super.key});

  final String destination;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ClinicsBloc, ClinicsState>(
      builder: (context, state) {
        final previous = switch (state) {
          ClinicsLoaded(:final clinics) => clinics,
          ClinicsLoading(:final previous) => previous,
          ClinicsFailure(:final previous) => previous,
          _ => const <Clinic>[],
        };
        final query = switch (state) {
          ClinicsLoaded(:final query) => query,
          ClinicsLoading(:final query) => query,
          ClinicsFailure(:final query) => query,
          _ => '',
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('clinic-search'),
              onChanged: (value) =>
                  context.read<ClinicsBloc>().add(ClinicSearchChanged(value)),
              decoration: const InputDecoration(
                hintText: 'Rechercher une clinique',
                prefixIcon: Icon(Icons.search),
                suffixIcon: Icon(Icons.tune),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (state is ClinicsInitial ||
                (state is ClinicsLoading && previous.isEmpty))
              const _ClinicLoadingState()
            else if (state is ClinicsFailure && previous.isEmpty)
              _ClinicErrorState(message: state.message, query: query)
            else if (state is ClinicsLoaded && state.clinics.isEmpty)
              const _ClinicEmptyState()
            else ...[
              if (state is ClinicsFailure) _InlineError(message: state.message),
              for (final clinic in previous)
                _ClinicCard(clinic: clinic, destination: destination),
              if (state is ClinicsLoaded && state.hasMore)
                TextButton.icon(
                  onPressed: state.loadingMore
                      ? null
                      : () => context.read<ClinicsBloc>().add(
                          const ClinicsNextPageRequested(),
                        ),
                  icon: state.loadingMore
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: const Text('Voir plus de cliniques'),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ClinicLoadingState extends StatelessWidget {
  const _ClinicLoadingState();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < 3; index++)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                CircleAvatar(child: Icon(Icons.local_hospital_outlined)),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(),
                      SizedBox(height: AppSpacing.xs),
                      LinearProgressIndicator(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _ClinicErrorState extends StatelessWidget {
  const _ClinicErrorState({required this.message, required this.query});

  final String message;
  final String query;

  @override
  Widget build(BuildContext context) => _EmptyMessage(
    icon: Icons.cloud_off_outlined,
    title: 'Impossible de charger les cliniques',
    message: message,
    action: 'Réessayer',
    onAction: () =>
        context.read<ClinicsBloc>().add(ClinicsRequested(query: query)),
  );
}

class _ClinicEmptyState extends StatelessWidget {
  const _ClinicEmptyState();

  @override
  Widget build(BuildContext context) => const _EmptyMessage(
    icon: Icons.search_off,
    title: 'Aucune clinique trouvée',
    message: 'Essayez un autre nom ou une autre ville.',
  );
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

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
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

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

class _ClinicCard extends StatelessWidget {
  const _ClinicCard({required this.clinic, required this.destination});

  final Clinic clinic;
  final String destination;

  @override
  Widget build(BuildContext context) {
    final location = [
      clinic.city,
      clinic.address,
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    return Card(
      child: ListTile(
        minVerticalPadding: AppSpacing.xs,
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          child: const Icon(Icons.local_hospital_outlined),
        ),
        title: Text(clinic.name),
        subtitle: Text(location.isEmpty ? 'Clinique' : location),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(
          Uri(
            path: '/screens/$destination',
            queryParameters: {'clinicId': clinic.id},
          ).toString(),
        ),
      ),
    );
  }
}
