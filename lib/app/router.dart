import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/session.dart';
import '../features/attendance/check_in_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/payslip/payslip_screen.dart';
import '../features/requests/request_form_screen.dart';
import '../features/shell/main_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: session,
    redirect: (context, state) {
      final signedIn = session.isSignedIn;
      final atLogin = state.matchedLocation == '/login';
      if (!signedIn && !atLogin) return '/login';
      if (signedIn && atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/', builder: (c, s) => const NotificationWatcher(child: MainShell())),
      GoRoute(path: '/notifications', builder: (c, s) => const NotificationsScreen()),
      GoRoute(path: '/checkin', builder: (c, s) => const CheckInScreen()),
      GoRoute(path: '/payslip', builder: (c, s) => const PayslipScreen()),
      GoRoute(path: '/form/:type', builder: (c, s) => RequestFormScreen(type: s.pathParameters['type']!, date: s.extra as DateTime?)),
    ],
  );
});
