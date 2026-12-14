import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/camera/camera_screen.dart';
import '../features/color_grading/color_grading_screen.dart';
import '../features/device_compat/device_compat_screen.dart';
import '../features/export/export_settings_screen.dart';
import '../features/filters/filters_screen.dart';
import '../features/library/media_library_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/permissions/permissions_screen.dart';
import '../features/presets/recording_presets_screen.dart';
import '../features/preview/video_preview_screen.dart';
import '../features/settings/app_settings_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/teleprompter/teleprompter_screen.dart';

abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String permissions = '/permissions';
  static const String camera = '/camera';
  static const String colorGrading = '/color-grading';
  static const String filters = '/filters';
  static const String teleprompter = '/teleprompter';
  static const String library = '/library';
  static const String preview = '/preview';
  static const String exportSettings = '/export';
  static const String presets = '/presets';
  static const String deviceCompat = '/device-compat';
  static const String settings = '/settings';
}

GoRouter createAppRouter({String initialLocation = AppRoutes.splash}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (BuildContext context, GoRouterState state) =>
            const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        builder: (BuildContext context, GoRouterState state) =>
            const PermissionsScreen(),
      ),
      GoRoute(
        path: AppRoutes.camera,
        builder: (BuildContext context, GoRouterState state) =>
            const CameraScreen(),
      ),
      GoRoute(
        path: AppRoutes.colorGrading,
        builder: (BuildContext context, GoRouterState state) =>
            const ColorGradingScreen(),
      ),
      GoRoute(
        path: AppRoutes.filters,
        builder: (BuildContext context, GoRouterState state) =>
            const FiltersScreen(),
      ),
      GoRoute(
        path: AppRoutes.teleprompter,
        builder: (BuildContext context, GoRouterState state) =>
            const TeleprompterScreen(),
      ),
      GoRoute(
        path: AppRoutes.library,
        builder: (BuildContext context, GoRouterState state) =>
            const MediaLibraryScreen(),
      ),
      GoRoute(
        path: AppRoutes.preview,
        builder: (BuildContext context, GoRouterState state) =>
            VideoPreviewScreen(
          sessionId: state.uri.queryParameters['sessionId'],
        ),
      ),
      GoRoute(
        path: AppRoutes.exportSettings,
        builder: (BuildContext context, GoRouterState state) =>
            ExportSettingsScreen(
          sessionId: state.uri.queryParameters['sessionId'],
        ),
      ),
      GoRoute(
        path: AppRoutes.presets,
        builder: (BuildContext context, GoRouterState state) =>
            const RecordingPresetsScreen(),
      ),
      GoRoute(
        path: AppRoutes.deviceCompat,
        builder: (BuildContext context, GoRouterState state) =>
            const DeviceCompatScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (BuildContext context, GoRouterState state) =>
            const AppSettingsScreen(),
      ),
    ],
  );
}
