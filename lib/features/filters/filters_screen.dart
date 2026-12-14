import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/cube_parser.dart';
import '../../core/utils/lut_storage.dart';
import '../../platform/lut_file_picker.dart';
import '../color_grading/built_in_looks.dart';

class FiltersScreen extends ConsumerWidget {
  const FiltersScreen({super.key});

  Future<void> _importCubeDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final pathCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    PickedLutDocument? selectedDoc;
    bool isPicking = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: CreatorColors.surface,
          title: const Text('Import Color Preset (.cube)',
              style: CreatorTypography.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Supports standard 17, 33, or 65 color preset files (.cube). Browse from Downloads, Documents, or enter text/path below.',
                  style: CreatorTypography.caption,
                ),
                const SizedBox(height: CreatorSpacing.s12),
                FilledButton.tonalIcon(
                  onPressed: isPicking
                      ? null
                      : () async {
                          setLocal(() {
                            isPicking = true;
                            errorMsg = null;
                          });
                          try {
                            final picked = await ref
                                .read(lutFilePickerProvider)
                                .pickCubeFile();
                            if (!ctx.mounted) return;
                            if (picked == null) {
                              setLocal(() => isPicking = false);
                              return;
                            }
                            CubeLutParser.validateFileName(picked.displayName);
                            pathCtrl.clear();
                            contentCtrl.clear();
                            setLocal(() {
                              isPicking = false;
                              selectedDoc = picked;
                              errorMsg = null;
                            });
                          } on CubeParseException catch (e) {
                            if (!ctx.mounted) return;
                            setLocal(() {
                              isPicking = false;
                              selectedDoc = null;
                              errorMsg = e.message;
                            });
                          } on LutPickerException catch (e) {
                            if (!ctx.mounted) return;
                            setLocal(() {
                              isPicking = false;
                              selectedDoc = null;
                              errorMsg = e.message;
                            });
                          } catch (_) {
                            if (!ctx.mounted) return;
                            setLocal(() {
                              isPicking = false;
                              selectedDoc = null;
                              errorMsg =
                                  'Unable to open the selected color preset file.';
                            });
                          }
                        },
                  icon: isPicking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open_outlined),
                  label: Text(isPicking ? 'Opening Picker...' : 'Browse Files'),
                ),
                if (selectedDoc != null) ...[
                  const SizedBox(height: CreatorSpacing.s8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CreatorSpacing.s12,
                      vertical: CreatorSpacing.s8,
                    ),
                    decoration: BoxDecoration(
                      color: CreatorColors.elevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: CreatorColors.accent),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.insert_drive_file_outlined,
                          size: 18,
                          color: CreatorColors.accentActive,
                        ),
                        const SizedBox(width: CreatorSpacing.s8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedDoc!.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CreatorTypography.bodySmall.copyWith(
                                  color: CreatorColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${(selectedDoc!.sizeBytes / 1024).toStringAsFixed(1)} KB • Ready to apply',
                                style: CreatorTypography.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear selected file',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setLocal(() => selectedDoc = null),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: CreatorSpacing.s12),
                TextField(
                  controller: pathCtrl,
                  style: CreatorTypography.bodySmall,
                  onChanged: (_) {
                    if (selectedDoc != null || errorMsg != null) {
                      setLocal(() {
                        selectedDoc = null;
                        errorMsg = null;
                      });
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'File Path or URI (optional)',
                    hintText: '/storage/emulated/0/Download/cinema.cube',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: CreatorSpacing.s12),
                TextField(
                  controller: contentCtrl,
                  maxLines: 5,
                  style: CreatorTypography.mono(size: 12),
                  onChanged: (_) {
                    if (selectedDoc != null || errorMsg != null) {
                      setLocal(() {
                        selectedDoc = null;
                        errorMsg = null;
                      });
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Or Paste Color Preset Text',
                    hintText: 'LUT_3D_SIZE 17\n0.0 0.0 0.0\n...',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: CreatorSpacing.s8),
                  Text(
                    errorMsg!,
                    style: CreatorTypography.caption
                        .copyWith(color: CreatorColors.recordRed),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  var raw = contentCtrl.text;
                  var fileName = 'custom_lut.cube';
                  var fallbackTitle = 'Custom Color Profile';

                  if (raw.trim().isNotEmpty) {
                    fallbackTitle = 'Custom Color Profile';
                  } else if (selectedDoc != null) {
                    CubeLutParser.validateFileName(selectedDoc!.displayName);
                    fileName = selectedDoc!.displayName;
                    fallbackTitle = CubeLutParser.titleFromFileName(fileName);
                    raw = selectedDoc!.content;
                  } else if (pathCtrl.text.trim().isNotEmpty) {
                    final doc = await ref
                        .read(lutFilePickerProvider)
                        .readPathOrUri(pathCtrl.text.trim());
                    CubeLutParser.validateFileName(doc.displayName);
                    fileName = doc.displayName;
                    fallbackTitle = CubeLutParser.titleFromFileName(fileName);
                    raw = doc.content;
                  } else {
                    setLocal(() {
                      errorMsg =
                          'Tap Browse Files to choose a .cube file, enter a path, or paste LUT text.';
                    });
                    return;
                  }

                  final parsed = CubeLutParser.parse(
                    raw,
                    fallbackTitle: fallbackTitle,
                  );

                  final storage = ref.read(lutStorageProvider);
                  final savedPath = await storage.saveImportedCubeFile(
                    fileName: fileName,
                    rawCubeText: raw,
                  );

                  final current = ref.read(cameraEngineProvider).colorGrade;
                  final nextGrade = ColorGradeState(
                    lookId: 'custom_lut',
                    lutIntensity: 1.0,
                    splitPreviewPosition: current.splitPreviewPosition,
                    bakeIntoRecording: current.bakeIntoRecording,
                    lutSize: parsed.size,
                    lutTitle: parsed.title,
                    lutRgbaBytes: parsed.rgbaBytes,
                    activeLutFilePath: savedPath,
                  );

                  await ref.read(presetRepositoryProvider).saveColorPreset(
                        id: LutStorage.presetIdForName(parsed.title),
                        name: parsed.title,
                        grade: nextGrade,
                        lutPath: savedPath,
                      );

                  await ref
                      .read(cameraEngineProvider.notifier)
                      .applyColorGrade(nextGrade);

                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    showCreatorToast(
                      context,
                      'Applied color preset "${parsed.title}".',
                    );
                  }
                } on CubeParseException catch (e) {
                  setLocal(
                    () => errorMsg =
                        'This color preset file is not valid: ${e.message}',
                  );
                } on LutPickerException catch (e) {
                  setLocal(() => errorMsg = e.message);
                } catch (_) {
                  setLocal(
                    () => errorMsg =
                        'Unable to read this color preset file. Please check the file and try again.',
                  );
                }
              },
              child: const Text('Check & Apply'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(cameraEngineProvider);
    final notifier = ref.read(cameraEngineProvider.notifier);
    final grade = engine.colorGrade;
    final presets =
        ref.watch(colorPresetsStreamProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Color Looks & Presets')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CreatorSpacing.s16),
          children: [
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
            if (!grade.isIdentity && !grade.bakeIntoRecording) ...[
              const SizedBox(height: CreatorSpacing.s8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: CreatorSpacing.s12,
                  vertical: CreatorSpacing.s8,
                ),
                decoration: BoxDecoration(
                  color: CreatorColors.warningAmber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: CreatorColors.warningAmber.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: CreatorColors.warningAmber,
                    ),
                    const SizedBox(width: CreatorSpacing.s8),
                    Expanded(
                      child: Text(
                        '"${grade.displayLabel}" is active in preview only. Enable "Apply Colour Look to Recordings" to include it in recorded MP4 files.',
                        style: CreatorTypography.caption
                            .copyWith(color: CreatorColors.textPrimary),
                      ),
                    ),
                    TextButton(
                      onPressed: () => notifier.applyColorGrade(
                        grade.copyWith(bakeIntoRecording: true),
                      ),
                      child: const Text('Enable'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: CreatorSpacing.s16),
            const Text('Built-in Looks', style: CreatorTypography.title),
            const SizedBox(height: CreatorSpacing.s12),
            Wrap(
              spacing: CreatorSpacing.s8,
              runSpacing: CreatorSpacing.s8,
              children: BuiltInLooks.all.map((look) {
                return CreatorChip(
                  label: look.name,
                  selected: grade.lookId == look.id && grade.lutSize == 0,
                  onTap: () => notifier.applyColorGrade(
                    look.grade.copyWith(
                      lutIntensity: grade.lutIntensity,
                      splitPreviewPosition: grade.splitPreviewPosition,
                      bakeIntoRecording: grade.bakeIntoRecording,
                      clearLut: true,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: CreatorSpacing.s16),
            CreatorCard(
              child: Column(
                children: [
                  CreatorProSlider(
                    label: 'Color Look Strength',
                    valueLabel: '${(grade.lutIntensity * 100).round()}%',
                    value: grade.lutIntensity,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(lutIntensity: v),
                    ),
                  ),
                  CreatorProSlider(
                    label: 'Compare Original & Edited',
                    valueLabel: grade.splitPreviewPosition >= 0.99
                        ? 'Edited'
                        : '${(grade.splitPreviewPosition * 100).round()}%',
                    value: grade.splitPreviewPosition,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.applyColorGrade(
                      grade.copyWith(splitPreviewPosition: v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _importCubeDialog(context, ref),
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Import Color Preset'),
                  ),
                ),
                if (grade.lutSize > 0) ...[
                  const SizedBox(width: CreatorSpacing.s8),
                  OutlinedButton(
                    onPressed: () => notifier.applyColorGrade(
                      grade.copyWith(lookId: 'natural', clearLut: true),
                    ),
                    child: const Text('Remove Preset'),
                  ),
                ],
              ],
            ),
            if (grade.lutSize > 0) ...[
              const SizedBox(height: CreatorSpacing.s12),
              CreatorCard(
                child: Row(
                  children: [
                    const Icon(Icons.gradient_rounded,
                        color: CreatorColors.accentActive),
                    const SizedBox(width: CreatorSpacing.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            grade.lutTitle ?? 'Custom Color Profile',
                            style: CreatorTypography.body,
                          ),
                          Text(
                            'Custom Color Profile (${grade.lutSize}×${grade.lutSize}×${grade.lutSize})',
                            style: CreatorTypography.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (presets.isNotEmpty) ...[
              const SizedBox(height: CreatorSpacing.s16),
              const Text('Saved Color Looks', style: CreatorTypography.title),
              const SizedBox(height: CreatorSpacing.s8),
              Wrap(
                spacing: CreatorSpacing.s8,
                runSpacing: CreatorSpacing.s8,
                children: presets.map((preset) {
                  return CreatorChip(
                    label: preset.name,
                    selected: grade.lutTitle != null &&
                        grade.lutTitle == preset.name &&
                        grade.lutSize > 0,
                    onTap: () async {
                      try {
                        final restored = await ref
                            .read(lutStorageProvider)
                            .loadGradeFromPreset(
                              preset,
                              bakeIntoRecording: grade.bakeIntoRecording,
                            );
                        await notifier.applyColorGrade(restored);
                        if (context.mounted) {
                          showCreatorToast(
                              context, 'Applied "${preset.name}".');
                        }
                      } catch (_) {
                        if (context.mounted) {
                          showCreatorToast(
                            context,
                            'Unable to apply this saved look.',
                            isWarning: true,
                          );
                        }
                      }
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
