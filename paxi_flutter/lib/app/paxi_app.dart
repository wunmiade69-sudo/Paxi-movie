import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/routing/app_router.dart';
import '../core/theme/paxi_theme.dart';

class PaxiApp extends ConsumerWidget {
  const PaxiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'PAXI Movie',
      debugShowCheckedModeBanner: false,
      theme: PaxiTheme.dark,
      routerConfig: router,
    );
  }
}
