import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ui/home/home_screen.dart';
import '../ui/profiles/profiles_screen.dart';
import '../ui/proxies/proxy_group_screen.dart';
import '../ui/rules/rules_editor_screen.dart';
import '../ui/logs/logs_screen.dart';

/// All named routes in one place — no magic strings elsewhere.
abstract class AppRoutes {
  static const home = '/';
  static const profiles = '/profiles';
  static const proxies = '/proxies';
  static const rules = '/rules';
  static const logs = '/logs';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      // Shell route wraps all screens in the bottom nav scaffold.
      ShellRoute(
        builder: (context, state, child) =>
            _AppShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: AppRoutes.profiles,
            builder: (context, state) => const ProfilesScreen(),
          ),
          GoRoute(
            path: AppRoutes.proxies,
            builder: (context, state) => const ProxyGroupScreen(),
          ),
          GoRoute(
            path: AppRoutes.rules,
            builder: (context, state) => const RulesEditorScreen(),
          ),
          GoRoute(
            path: AppRoutes.logs,
            builder: (context, state) => const LogsScreen(),
          ),
        ],
      ),
    ],
  );
});

/// Bottom navigation shell shared by all main screens.
class _AppShell extends StatelessWidget {
  const _AppShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indexForRoute(location),
        onDestinationSelected: (i) =>
            context.go(_routeForIndex(i)),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Profiles'),
          NavigationDestination(icon: Icon(Icons.hub_outlined), selectedIcon: Icon(Icons.hub), label: 'Proxies'),
          NavigationDestination(icon: Icon(Icons.rule_outlined), selectedIcon: Icon(Icons.rule), label: 'Rules'),
          NavigationDestination(icon: Icon(Icons.article_outlined), selectedIcon: Icon(Icons.article), label: 'Logs'),
        ],
      ),
    );
  }

  static int _indexForRoute(String location) {
    if (location.startsWith('/profiles')) return 1;
    if (location.startsWith('/proxies')) return 2;
    if (location.startsWith('/rules')) return 3;
    if (location.startsWith('/logs')) return 4;
    return 0;
  }

  static String _routeForIndex(int i) {
    switch (i) {
      case 1: return AppRoutes.profiles;
      case 2: return AppRoutes.proxies;
      case 3: return AppRoutes.rules;
      case 4: return AppRoutes.logs;
      default: return AppRoutes.home;
    }
  }
}