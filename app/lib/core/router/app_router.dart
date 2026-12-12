import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/auth_pages.dart';
import '../../features/screens/presentation/pages/screen_catalog_page.dart';
import '../../features/screens/presentation/pages/screen_page.dart';
import '../../features/screens/presentation/screen_catalog.dart';

GoRouter createAppRouter(AuthBloc authBloc) {
  final refresh = _AuthRouterRefresh(authBloc);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.matchedLocation;
      if (kDebugMode && path.startsWith('/screens')) return null;

      final authState = authBloc.state;
      const publicPaths = {
        '/splash',
        '/login',
        '/register',
        '/forgot-password',
        '/reset-password',
      };

      if (authState is AuthInitial || authState is AuthLoading) {
        return path == '/splash' || publicPaths.contains(path)
            ? null
            : '/splash';
      }

      if (authState case Authenticated(:final user)) {
        if (user.mustChangePassword && path != '/change-password') {
          return '/change-password';
        }
        if (!kDebugMode && path == '/screens') return _homeForRole(user.role);
        if (!kDebugMode && path.startsWith('/screens/')) {
          final screen = screenById(state.pathParameters['screenId'] ?? '');
          if (screen == null || !_canOpenScreen(user.role, screen)) {
            return _homeForRole(user.role);
          }
        }
        if (publicPaths.contains(path)) return _homeForRole(user.role);
        if (path == '/change-password' && !user.mustChangePassword) {
          return _homeForRole(user.role);
        }
        return null;
      }

      if (path == '/splash') return '/login';
      if (path == '/change-password' || !publicPaths.contains(path)) {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/splash'),
      GoRoute(
        path: '/splash',
        builder: (context, state) =>
            kDebugMode && state.uri.queryParameters['reference'] == 'true'
            ? DesignReferencePage(definition: screenById('1')!)
            : const SplashPage(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) =>
            kDebugMode && state.uri.queryParameters['reference'] == 'true'
            ? DesignReferencePage(definition: screenById('2')!)
            : const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) =>
            kDebugMode && state.uri.queryParameters['reference'] == 'true'
            ? DesignReferencePage(definition: screenById('3')!)
            : const RegisterPage(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) =>
            kDebugMode && state.uri.queryParameters['reference'] == 'true'
            ? DesignReferencePage(definition: screenById('4')!)
            : const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return kDebugMode && state.uri.queryParameters['reference'] == 'true'
              ? DesignReferencePage(
                  definition: screenById('5')!,
                  resetToken: token,
                )
              : ResetPasswordPage(token: token);
        },
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) =>
            kDebugMode && state.uri.queryParameters['reference'] == 'true'
            ? DesignReferencePage(definition: screenById('6')!)
            : const ChangePasswordPage(),
      ),
      GoRoute(
        path: '/screens',
        builder: (context, state) => const ScreenCatalogPage(),
      ),
      GoRoute(
        path: '/screens/:screenId',
        builder: (context, state) {
          final screen = screenById(state.pathParameters['screenId'] ?? '');
          return screen == null
              ? const UnknownScreenPage()
              : kDebugMode && state.uri.queryParameters['reference'] == 'true'
              ? DesignReferencePage(
                  definition: screen,
                  resetToken: state.uri.queryParameters['token'],
                  workflowData: state.uri.queryParameters,
                )
              : NativeScreenPage(definition: screen);
        },
      ),
    ],
    errorBuilder: (context, state) => const UnknownScreenPage(),
  );
}

String _homeForRole(String role) => switch (role.toUpperCase()) {
  'RECEPTIONIST' => '/screens/r1',
  'DOCTOR' => '/screens/d1',
  'ADMIN' => '/screens/a1',
  'SUPER_ADMIN' => '/screens/sa1',
  _ => '/screens/p1',
};

bool _canOpenScreen(String role, ScreenDefinition screen) {
  if (screen.id == 'm4') return true;
  final expectedRole = switch (role.toUpperCase()) {
    'PATIENT' => ScreenRole.patient,
    'RECEPTIONIST' => ScreenRole.receptionist,
    'DOCTOR' => ScreenRole.doctor,
    'ADMIN' => ScreenRole.admin,
    'SUPER_ADMIN' => ScreenRole.superAdmin,
    _ => null,
  };
  return screen.role == expectedRole;
}

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(AuthBloc bloc) {
    _subscription = bloc.stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
