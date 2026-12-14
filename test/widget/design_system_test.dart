import 'package:creatorlens/app/theme.dart';
import 'package:creatorlens/core/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: buildCreatorTheme(),
      home: Scaffold(body: Center(child: child)),
    );
  }

  testWidgets('CreatorRecordButton renders idle, recording, and paused states', (tester) async {
    var taps = 0;
    for (final state in RecordButtonState.values) {
      await tester.pumpWidget(
        wrap(
          CreatorRecordButton(
            state: state,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Record button (${state.name})'), findsOneWidget);
      await tester.tap(find.byType(CreatorRecordButton));
    }
    expect(taps, equals(3));
  });

  testWidgets('CreatorCircleIconButton enforces >=48dp touch target', (tester) async {
    await tester.pumpWidget(
      wrap(
        CreatorCircleIconButton(
          icon: Icons.tune_rounded,
          label: 'Pro Controls',
          onPressed: () {},
        ),
      ),
    );
    final size = tester.getSize(find.byType(CreatorCircleIconButton));
    expect(size.width, greaterThanOrEqualTo(CreatorSpacing.minTouchTarget));
    expect(size.height, greaterThanOrEqualTo(CreatorSpacing.minTouchTarget));
  });

  testWidgets('CreatorChip disabled state ignores taps and exposes tooltip reason', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      wrap(
        CreatorChip(
          label: '4K60',
          enabled: false,
          disabledReason: 'Requires Phase 2 probe',
          onTap: () => tapped = true,
        ),
      ),
    );
    await tester.tap(find.text('4K60'));
    expect(tapped, isFalse);
    expect(find.byType(Tooltip), findsOneWidget);
  });

  testWidgets('CreatorCapabilityBadge shows all support labels', (tester) async {
    await tester.pumpWidget(
      wrap(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CreatorCapabilityBadge(status: CapabilitySupportStatus.supported),
            CreatorCapabilityBadge(status: CapabilitySupportStatus.limited),
            CreatorCapabilityBadge(status: CapabilitySupportStatus.unsupported),
            CreatorCapabilityBadge(status: CapabilitySupportStatus.unverified),
          ],
        ),
      ),
    );
    expect(find.text('Supported'), findsOneWidget);
    expect(find.text('Limited'), findsOneWidget);
    expect(find.text('Unsupported'), findsOneWidget);
    expect(find.text('Unverified'), findsOneWidget);
  });
}
