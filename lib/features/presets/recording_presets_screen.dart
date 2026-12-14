import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';

class RecordingPresetsScreen extends ConsumerWidget {
  const RecordingPresetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presetsAsync = ref.watch(recordingPresetsStreamProvider);
    final engine = ref.watch(cameraEngineProvider);
    final uiMode = ref.watch(cameraSkeletonUiProvider).mode;
    final notifier = ref.read(cameraEngineProvider.notifier);

    Future<void> savePresetDialog() async {
      final ctrl = TextEditingController();
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: CreatorColors.surface,
          title:
              const Text('Save Camera Settings', style: CreatorTypography.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${uiMode.label} • ${engine.selectedResolution.label} • '
                '${engine.selectedFps} FPS • '
                '${engine.selectedCodec.name == 'hevc' ? 'High-Efficiency Video (HEVC)' : 'Standard Video (H.264)'}',
                style: CreatorTypography.caption,
              ),
              const SizedBox(height: CreatorSpacing.s12),
              TextField(
                controller: ctrl,
                autofocus: true,
                style: CreatorTypography.body,
                decoration: const InputDecoration(
                  hintText: 'e.g. YouTube Talking Head (4K • 30 FPS)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;
      await notifier.saveCurrentAsRecordingPreset(name);
      if (context.mounted) {
        showCreatorToast(context, 'Saved settings "$name".');
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Camera Settings')),
      body: SafeArea(
        child: presetsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Unable to load saved settings: $e')),
          data: (presets) => ListView(
            padding: const EdgeInsets.all(CreatorSpacing.s16),
            children: [
              ElevatedButton.icon(
                onPressed: savePresetDialog,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Save Current Camera Settings'),
              ),
              const SizedBox(height: CreatorSpacing.s16),
              if (presets.isEmpty)
                const CreatorCard(
                  child: Text(
                    'No saved camera settings yet. Save your active recording format, resolution, video smoothness, guides, timer, and color look.',
                    style: CreatorTypography.bodySmall,
                  ),
                )
              else
                for (final preset in presets) ...[
                  CreatorCard(
                    onTap: () async {
                      await notifier.applyRecordingPreset(preset);
                      if (context.mounted) {
                        showCreatorToast(context, 'Applied "${preset.name}".');
                      }
                    },
                    child: Row(
                      children: [
                        const Icon(Icons.bookmarks_outlined,
                            color: CreatorColors.accent),
                        const SizedBox(width: CreatorSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(preset.name, style: CreatorTypography.title),
                              const SizedBox(height: CreatorSpacing.s4),
                              Text(
                                _describeConfig(preset.configJson),
                                style: CreatorTypography.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete Saved Settings',
                          icon: const Icon(Icons.delete_outline,
                              color: CreatorColors.recordRed),
                          onPressed: () => ref
                              .read(presetRepositoryProvider)
                              .deleteRecordingPreset(preset.id),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CreatorSpacing.s12),
                ],
            ],
          ),
        ),
      ),
    );
  }

  String _describeConfig(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final mode = switch (map['mode']) {
        'dual' => 'Record Both Formats',
        'landscape' => 'YouTube (16:9)',
        'portrait' => 'Reels & Shorts (9:16)',
        'square' => 'Square (1:1)',
        'custom' => 'Custom Frame',
        _ => '${map['mode'] ?? 'Record Both Formats'}',
      };
      final res = switch (map['resolution']) {
        'p720' => 'HD (720p)',
        'p1080' => 'Full HD (1080p)',
        'p2k' => 'Quad HD (2K)',
        'p4k' => 'Ultra HD (4K)',
        _ => '${map['resolution'] ?? 'Full HD (1080p)'}',
      };
      final fps = map['fps'] ?? 30;
      final codec = map['codec'] == 'hevc' ? 'HEVC' : 'H.264';
      return '$mode • $res • $fps FPS • $codec';
    } catch (_) {
      return 'Saved camera settings';
    }
  }
}
