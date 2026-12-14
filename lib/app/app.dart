import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'router.dart';
import 'theme.dart';

class CreatorLensApp extends StatefulWidget {
  const CreatorLensApp({
    super.key,
    this.initialLocation = AppRoutes.splash,
  });

  final String initialLocation;

  @override
  State<CreatorLensApp> createState() => _CreatorLensAppState();
}

class _CreatorLensAppState extends State<CreatorLensApp> {
  late final GoRouter _router =
      createAppRouter(initialLocation: widget.initialLocation);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'CreatorLENS',
      debugShowCheckedModeBanner: false,
      theme: buildCreatorTheme(),
      routerConfig: _router,
    );
  }
}
