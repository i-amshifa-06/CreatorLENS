import 'package:creatorlens/app/providers.dart';
import 'package:creatorlens/core/utils/lut_storage.dart';
import 'package:creatorlens/data/db/app_database.dart';
import 'package:creatorlens/features/filters/filters_screen.dart';
import 'package:creatorlens/platform/lut_file_picker.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLutFilePicker implements LutFilePicker {
  PickedLutDocument? nextPickedDoc;
  LutPickerException? nextError;

  @override
  Future<PickedLutDocument?> pickCubeFile() async {
    if (nextError != null) throw nextError!;
    return nextPickedDoc;
  }

  @override
  Future<PickedLutDocument> readPathOrUri(String pathOrUri) async {
    if (nextError != null) throw nextError!;
    return nextPickedDoc ??
        const PickedLutDocument(
          displayName: 'fallback.cube',
          uri: '',
          content: '',
          sizeBytes: 0,
        );
  }
}

String _valid33CubeText() {
  final buf = StringBuffer()
    ..writeln('TITLE "Cinematic One"')
    ..writeln('LUT_3D_SIZE 33');
  for (var b = 0; b < 33; b++) {
    for (var g = 0; g < 33; g++) {
      for (var r = 0; r < 33; r++) {
        buf.writeln(
          '${(r / 32).toStringAsFixed(4)} ${(g / 32).toStringAsFixed(4)} ${(b / 32).toStringAsFixed(4)}',
        );
      }
    }
  }
  return buf.toString();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Import Color Preset dialog supports Browse Files, shows filename, validates, and persists 33-size LUT',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final fakePicker = _FakeLutFilePicker();
    final storage = LutStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          lutFilePickerProvider.overrideWithValue(fakePicker),
          lutStorageProvider.overrideWithValue(storage),
        ],
        child: const MaterialApp(home: FiltersScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Open import dialog
    await tester.tap(find.text('Import Color Preset'));
    await tester.pumpAndSettle();
    expect(find.text('Browse Files'), findsOneWidget);

    // 1. Test invalid non-.cube selection shows meaningful error
    fakePicker.nextPickedDoc = const PickedLutDocument(
      displayName: 'invalid_image.png',
      uri: 'content://downloads/1',
      content: 'not a lut',
      sizeBytes: 9,
    );
    await tester.tap(find.text('Browse Files'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unsupported file'), findsOneWidget);

    // 2. Test valid 33-size LUT with spaces in filename shows selected filename before applying
    final cubeText = _valid33CubeText();
    fakePicker.nextPickedDoc = PickedLutDocument(
      displayName: 'CREATORLENS Cinematic One 33.cube',
      uri: 'content://downloads/2',
      content: cubeText,
      sizeBytes: cubeText.length,
    );
    await tester.tap(find.text('Browse Files'));
    await tester.pumpAndSettle();

    expect(find.text('CREATORLENS Cinematic One 33.cube'), findsOneWidget);
    expect(find.textContaining('Ready to apply'), findsOneWidget);

    // 3. Tap Check & Apply -> updates state, persists LUT file & saved look chip
    await tester.tap(find.text('Check & Apply'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Custom Color Profile (33×33×33)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Custom Color Profile (33×33×33)'), findsOneWidget);
    expect(find.text('Cinematic One'), findsWidgets);

    final restored = await storage.loadActiveColorGrade();
    expect(restored, isNotNull);
    expect(restored!.lutSize, 33);
    expect(restored.lutTitle, 'Cinematic One');
    expect(restored.lutRgbaBytes?.length, 33 * 33 * 33 * 4);

    // Clear SnackBar / stream timers cleanly before Drift teardown.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
