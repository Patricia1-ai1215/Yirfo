import 'core/ui/app_material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/theme/presentation/locale_cubit.dart';
import 'features/theme/presentation/theme_cubit.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class YirfoApp extends StatefulWidget {
  const YirfoApp({required this.authBloc, super.key});

  final AuthBloc authBloc;

  @override
  State<YirfoApp> createState() => _YirfoAppState();
}

class _YirfoAppState extends State<YirfoApp> {
  late final GoRouter _router = createAppRouter(widget.authBloc);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocaleCubit, Locale>(
      builder: (context, locale) => BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) => MaterialApp.router(
          title: 'YirfoHqueue',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          locale: locale,
          supportedLocales: const [Locale('fr'), Locale('en')],
          // ignore: deprecated_member_use
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
