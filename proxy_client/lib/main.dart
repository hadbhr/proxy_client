import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'ui/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    // ProviderScope is required — it's the Riverpod root.
    // Every provider in the app is accessible below this widget.
    const ProviderScope(child: ProxyClientApp()),
  );
}

class ProxyClientApp extends ConsumerWidget {
  const ProxyClientApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'ProxyClient',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark, // default to dark — change to a settings provider later
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}