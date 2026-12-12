import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/localization/app_text.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/ui/app_material.dart';
import 'locale_cubit.dart';
import 'theme_cubit.dart';

class AppPreferencesDialog extends StatelessWidget {
  const AppPreferencesDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleCubit>().state;
    final themeMode = context.watch<ThemeCubit>().state;
    return AlertDialog(
      title: Text(appText(context, 'Préférences', 'Preferences')),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<ThemeMode>(
              initialValue: themeMode,
              decoration: InputDecoration(
                labelText: appText(context, 'Apparence', 'Appearance'),
                prefixIcon: const Icon(Icons.brightness_6_outlined),
              ),
              items: [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text(appText(context, 'Selon le système', 'System')),
                ),
                DropdownMenuItem(
                  value: ThemeMode.light,
                  child: Text(appText(context, 'Clair', 'Light')),
                ),
                DropdownMenuItem(
                  value: ThemeMode.dark,
                  child: Text(appText(context, 'Sombre', 'Dark')),
                ),
              ],
              onChanged: (mode) {
                if (mode != null) context.read<ThemeCubit>().setThemeMode(mode);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: locale.languageCode,
              decoration: InputDecoration(
                labelText: appText(context, 'Langue', 'Language'),
                prefixIcon: const Icon(Icons.language),
              ),
              items: const [
                DropdownMenuItem(value: 'fr', child: Text('Français')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (language) {
                if (language != null) {
                  context.read<LocaleCubit>().setLanguage(language);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(appText(context, 'Fermer', 'Close')),
        ),
      ],
    );
  }
}
