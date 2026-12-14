import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import 'built_in_looks.dart';

class ColorGradingScreen extends ConsumerWidget {
  const ColorGradingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(cameraEngineProvider);
    final notifier = ref.read(cameraEngineProvider.notifier);
    final grade = engine.colorGrade;

    Future<void> savePresetDialog() async {
      final controller = TextEditingController();
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: CreatorColors.surface,
          title: const Text('Save My Look', style: CreatorTypography.title),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: CreatorTypography.body,
            decoration: const InputDecoration(
              hintText: 'e.g. Studio Daylight',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final trimmed = controller.text.trim();
                if (trimmed.isNotEmpty) Navigator.of(ctx).pop(trimmed);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;
      await ref.read(presetRepositoryProvider).saveColorPreset(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            name: name,
            grade: grade,
            lutPath: grade.activeLutFilePath ?? grade.lutTitle,
          );
      if (context.mounted) {
        showCreatorToast(context, 'Saved look "$name".');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Adjust Colors'),
        actions: [
          IconButton(
            tooltip: 'Save My Look',
            onPressed: savePresetDialog,
            icon: const Icon(Icons.bookmark_add_outlined),
          ),
          TextButton(
            onPressed: () => notifier.applyColorGrade(
              ColorGradeState(bakeIntoRecording: grade.bakeIntoRecording),
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CreatorSpacing.s16),
          children: [
            CreatorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Current Color Look',
                          style: CreatorTypography.title,
                        ),
                      ),
                      Text(
                        grade.lutTitle ?? grade.lookId.toUpperCase(),
                        style: CreatorTypography.mono(
                          size: 13,
                          color: CreatorColors.accentActive,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CreatorSpacing.s8),
                  CreatorProSlider(
                    label: 'Compare Original & Edited',
                    valueLabel: grade.splitPreviewPosition >= 0.99
                        ? 'Edited'
                        : grade.splitPreviewPosition <= 0.01
                            ? 'Original'
                            : '${(grade.splitPreviewPosition * 100).round()}%',
                    value: grade.splitPreviewPosition,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(splitPreviewPosition: v),
                    ),
                  ),
                  Wrap(
                    spacing: CreatorSpacing.s8,
                    children: [
                      CreatorChip(
                        label: 'Original',
                        selected: grade.splitPreviewPosition <= 0.01,
                        onTap: () => notifier.applyColorGrade(
                          grade.copyWith(splitPreviewPosition: 0.0),
                        ),
                      ),
                      CreatorChip(
                        label: '50/50 Split',
                        selected: (grade.splitPreviewPosition - 0.5).abs() < 0.05,
                        onTap: () => notifier.applyColorGrade(
                          grade.copyWith(splitPreviewPosition: 0.5),
                        ),
                      ),
                      CreatorChip(
                        label: 'Edited',
                        selected: grade.splitPreviewPosition >= 0.99,
                        onTap: () => notifier.applyColorGrade(
                          grade.copyWith(splitPreviewPosition: 1.0),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              child: Column(
                children: [
                  CreatorProSlider(
                    label: 'Brightness',
                    valueLabel: grade.exposure.toStringAsFixed(2),
                    value: grade.exposure,
                    min: -2.0,
                    max: 2.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(exposure: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Light & Dark Balance',
                    valueLabel: grade.contrast.toStringAsFixed(2),
                    value: grade.contrast,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(contrast: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Color Intensity',
                    valueLabel: grade.saturation.toStringAsFixed(2),
                    value: grade.saturation,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(saturation: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Warmth',
                    valueLabel: grade.temperature.toStringAsFixed(0),
                    value: grade.temperature,
                    min: -100,
                    max: 100,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(temperature: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Color Tone',
                    valueLabel: grade.tint.toStringAsFixed(0),
                    value: grade.tint,
                    min: -100,
                    max: 100,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(tint: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Bright Areas',
                    valueLabel: grade.highlights.toStringAsFixed(2),
                    value: grade.highlights,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(highlights: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Dark Areas',
                    valueLabel: grade.shadows.toStringAsFixed(2),
                    value: grade.shadows,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(shadows: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Brightest Whites',
                    valueLabel: grade.whites.toStringAsFixed(2),
                    value: grade.whites,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(whites: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Deepest Blacks',
                    valueLabel: grade.blacks.toStringAsFixed(2),
                    value: grade.blacks,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(blacks: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Detail',
                    valueLabel: grade.sharpness.toStringAsFixed(2),
                    value: grade.sharpness,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(sharpness: v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              child: CreatorToggleRow(
                title: 'Apply Colour Look to Recordings',
                subtitle: grade.bakeIntoRecording
                    ? 'On: recorded videos keep the selected look and .cube preset.'
                    : 'Off: records original ungraded video and saves color look for later export.',
                value: grade.bakeIntoRecording,
                onChanged: (v) => notifier.applyColorGrade(
                  grade.copyWith(bakeIntoRecording: v),
                ),
              ),
            ),
            const SizedBox(height: CreatorSpacing.s16),
            _SavedColorPresetsSection(
              currentGrade: grade,
              onApplyPreset: (decoded) => notifier.applyColorGrade(decoded),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedColorPresetsSection extends ConsumerWidget {
  const _SavedColorPresetsSection({
    required this.currentGrade,
    required this.onApplyPreset,
  });

  final ColorGradeState currentGrade;
  final Future<void> Function(ColorGradeState) onApplyPreset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presetsAsync = ref.watch(colorPresetsStreamProvider);
    final presets = presetsAsync.asData?.value ?? const [];
    if (presets.isEmpty) {
      return const CreatorCard(
        child: Text(
          'No custom color looks saved yet. Tap the bookmark icon above to save your current color adjustments.',
          style: CreatorTypography.bodySmall,
        ),
      );
    }

    return CreatorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Saved Color Looks', style: CreatorTypography.title),
          const SizedBox(height: CreatorSpacing.s8),
          for (final preset in presets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(preset.name, style: CreatorTypography.body),
              subtitle: preset.lutPath != null
                  ? Text(
                      'Color Preset: ${preset.lutPath!.split(RegExp(r'[/\\]')).last}',
                      style: CreatorTypography.caption,
                    )
                  : null,
              onTap: () async {
                try {
                  final restored =
                      await ref.read(lutStorageProvider).loadGradeFromPreset(
                            preset,
                            bakeIntoRecording: currentGrade.bakeIntoRecording,
                          );
                  await onApplyPreset(restored);
                  if (context.mounted) {
                    showCreatorToast(context, 'Applied "${preset.name}".');
                  }
                } catch (_) {
                  if (context.mounted) {
                    showCreatorToast(
                      context,
                      'Unable to load this saved look.',
                      isWarning: true,
                    );
                  }
                }
              },
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Rename Look',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () async {
                      final ctrl = TextEditingController(text: preset.name);
                      final newName = await showDialog<String>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: CreatorColors.surface,
                          title: const Text('Rename Look',
                              style: CreatorTypography.title),
                          content: TextField(
                            controller: ctrl,
                            autofocus: true,
                            style: CreatorTypography.body,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () {
                                final t = ctrl.text.trim();
                                if (t.isNotEmpty) Navigator.of(ctx).pop(t);
                              },
                              child: const Text('Rename'),
                            ),
                          ],
                        ),
                      );
                      if (newName != null && newName.isNotEmpty) {
                        await ref
                            .read(presetRepositoryProvider)
                            .renameColorPreset(preset.id, newName);
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Delete Look',
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: CreatorColors.recordRed),
                    onPressed: () => ref
                        .read(presetRepositoryProvider)
                        .deleteColorPreset(preset.id),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
