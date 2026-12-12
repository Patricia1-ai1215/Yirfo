import '../../../../core/ui/app_material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/localization/app_text.dart';
import '../screen_catalog.dart';

class ScreenCatalogPage extends StatelessWidget {
  const ScreenCatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = <ScreenRole, List<ScreenDefinition>>{};
    for (final screen in screenCatalog) {
      groups.putIfAbsent(screen.role, () => []).add(screen);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Écrans YirfoHqueue'),
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.sm),
        children: [
          Text(
            'Parcours et écrans',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Ouvrez l’écran Flutter natif. Utilisez l’icône aperçu pour '
            'consulter la référence visuelle fournie.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                roleLabel(entry.key),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final screen in entry.value)
              Card(
                child: ListTile(
                  minVerticalPadding: AppSpacing.xs,
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    foregroundColor: Theme.of(
                      context,
                    ).colorScheme.onPrimaryContainer,
                    child: Text(screen.id.toUpperCase()),
                  ),
                  title: Text(screen.title),
                  subtitle: Text(screen.description),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Ouvrir la référence visuelle',
                        onPressed: () =>
                            context.go('/screens/${screen.id}?reference=true'),
                        icon: const Icon(Icons.image_outlined),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => context.go('/screens/${screen.id}'),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class UnknownScreenPage extends StatelessWidget {
  const UnknownScreenPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 48),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Écran introuvable',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(appText(context, 'Retour à l’accueil', 'Go home')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
