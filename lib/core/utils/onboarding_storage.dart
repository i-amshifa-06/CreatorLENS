import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persists first-time onboarding completion without modifying database schemas.
abstract final class OnboardingStorage {
  static const String _fileName = 'onboarding_completed.flag';

  /// Optional test hook to override persistence cleanly in widget tests.
  @visibleForTesting
  static bool? testCompletedOverride;

  static Future<bool> isCompleted() async {
    if (testCompletedOverride != null) {
      return testCompletedOverride!;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, _fileName));
      return await file.exists();
    } catch (_) {
      return false;
    }
  }

  static Future<void> markCompleted() async {
    if (testCompletedOverride != null) {
      testCompletedOverride = true;
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, _fileName));
      if (!await file.exists()) {
        await file.writeAsString('1', flush: true);
      }
    } catch (_) {
      // Ignore storage errors cleanly; onboarding remains accessible.
    }
  }
}
