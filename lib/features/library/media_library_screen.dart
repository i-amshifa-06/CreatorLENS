import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/bitrate_estimator.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/session_repository.dart';

class MediaLibraryScreen extends ConsumerWidget {
  const MediaLibraryScreen({super.key});

  Future<void> _renameDialog(
    BuildContext context,
    WidgetRef ref,
    RecordingSession session,
  ) async {
    final ctrl = TextEditingController(
      text: session.title ?? 'Video ${session.id}',
    );
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CreatorColors.surface,
        title: const Text('Rename Video', style: CreatorTypography.title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: CreatorTypography.body,
          decoration: const InputDecoration(border: OutlineInputBorder()),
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
    if (newTitle == null || newTitle.isEmpty) return;
    await ref.read(sessionRepositoryProvider).renameSession(session.id, newTitle);
  }

  Future<void> _deleteDialog(
    BuildContext context,
    WidgetRef ref,
    RecordingSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CreatorColors.surface,
        title: const Text('Delete Video?', style: CreatorTypography.title),
        content: const Text(
          'Removes this video from My Videos and clears temporary app copies. Copies already saved to your phone gallery stay safe.',
          style: CreatorTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CreatorColors.recordRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(sessionRepositoryProvider).deleteSession(session.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(sessionsStreamProvider);
    final engine = ref.watch(cameraEngineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Videos'),
        actions: [
          IconButton(
            tooltip: 'Check for unfinished recordings',
            onPressed: () async {
              final recovered = await ref
                  .read(cameraEngineProvider.notifier)
                  .scanForCrashRecovery();
              if (context.mounted) {
                showCreatorToast(
                  context,
                  recovered > 0
                      ? 'Recovered $recovered unfinished video(s).'
                      : 'No unfinished recordings found.',
                );
              }
            },
            icon: const Icon(Icons.restore_page_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(CreatorSpacing.s16),
            child: SkeletonStatusBanner(
              message: 'Unable to load your videos: $err',
            ),
          ),
          data: (sessions) {
            if (sessions.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(CreatorSpacing.s16),
                children: [
                  CreatorCard(
                    padding: const EdgeInsets.all(CreatorSpacing.s24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.video_library_outlined,
                          size: 40,
                          color: CreatorColors.textSecondary,
                        ),
                        const SizedBox(height: CreatorSpacing.s12),
                        const Text(
                          'No Videos Yet',
                          style: CreatorTypography.title,
                        ),
                        const SizedBox(height: CreatorSpacing.s8),
                        Text(
                          'Record a clip from the Camera screen to watch, save, and share your YouTube and Reels/Shorts videos here.',
                          style: CreatorTypography.bodySmall.copyWith(
                            color: CreatorColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(CreatorSpacing.s16),
              itemCount: sessions.length + (engine.recoveredSessionCount > 0 ? 1 : 0),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: CreatorSpacing.s12),
              itemBuilder: (context, index) {
                if (engine.recoveredSessionCount > 0 && index == 0) {
                  return Container(
                    padding: const EdgeInsets.all(CreatorSpacing.s12),
                    decoration: BoxDecoration(
                      color: CreatorColors.successGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
                      border: Border.all(color: CreatorColors.successGreen),
                    ),
                    child: Text(
                      'Recovered Videos: ${engine.recoveredSessionCount} interrupted recording(s) were safely restored.',
                      style: CreatorTypography.caption
                          .copyWith(color: CreatorColors.successGreen),
                    ),
                  );
                }

                final sessionIndex =
                    engine.recoveredSessionCount > 0 ? index - 1 : index;
                final session = sessions[sessionIndex];
                final outputs = SessionRepository.parseOutputs(session.outputsJson);
                final displayTitle = session.title ?? 'Video ${session.id}';
                final statusColor = switch (session.status) {
                  'finalized' => CreatorColors.successGreen,
                  'recovered' => CreatorColors.warningAmber,
                  'failed' => CreatorColors.recordRed,
                  _ => CreatorColors.textSecondary,
                };
                final statusLabel = switch (session.status) {
                  'finalized' => 'READY',
                  'recovered' => 'RECOVERED',
                  'failed' => 'INCOMPLETE',
                  _ => session.status.toUpperCase(),
                };

                return CreatorCard(
                  onTap: () =>
                      context.push('${AppRoutes.preview}?sessionId=${session.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              displayTitle,
                              style: CreatorTypography.title,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: CreatorSpacing.s8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                CreatorSpacing.pillRadius,
                              ),
                            ),
                            child: Text(
                              statusLabel,
                              style: CreatorTypography.mono(
                                size: 11,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CreatorSpacing.s8),
                      if (outputs.isEmpty)
                        Text(
                          'No saved video files for this recording.',
                          style: CreatorTypography.caption.copyWith(
                            color: CreatorColors.textSecondary,
                          ),
                        )
                      else
                        for (final out in outputs)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: CreatorSpacing.s4),
                            child: Text(
                              '${_friendlyRole(out.role)}: ${out.width}x${out.height} • '
                              '${out.codec.toUpperCase()} • '
                              '${TimecodeFormatter.formatDuration(Duration(milliseconds: out.durationMs))} • '
                              '${BitrateEstimator.formatBytesCompact(out.fileSizeBytes)}',
                              style: CreatorTypography.mono(
                                size: 12,
                                color: CreatorColors.textSecondary,
                              ),
                            ),
                          ),
                      const SizedBox(height: CreatorSpacing.s8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            tooltip: 'Watch',
                            icon: const Icon(Icons.play_circle_outline, size: 20),
                            onPressed: () => context.push(
                              '${AppRoutes.preview}?sessionId=${session.id}',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Save Video',
                            icon: const Icon(Icons.ios_share_outlined, size: 20),
                            onPressed: () => context.push(
                              '${AppRoutes.exportSettings}?sessionId=${session.id}',
                            ),
                          ),
                          if (outputs.isNotEmpty)
                            IconButton(
                              tooltip: 'Share Video',
                              icon: const Icon(Icons.share_outlined, size: 20),
                              onPressed: () async {
                                final ok = await ref
                                    .read(cameraBridgeProvider)
                                    .shareFile(outputs.first.filePath, 'video/mp4');
                                if (!ok && context.mounted) {
                                  showCreatorToast(
                                    context,
                                    'Unable to open the share menu for this video.',
                                    isWarning: true,
                                  );
                                }
                              },
                            ),
                          IconButton(
                            tooltip: 'Rename',
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () => _renameDialog(context, ref, session),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: CreatorColors.recordRed),
                            onPressed: () => _deleteDialog(context, ref, session),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  static String _friendlyRole(String role) => switch (role.toLowerCase()) {
        'landscape' => 'YouTube (16:9)',
        'portrait' => 'Reels & Shorts (9:16)',
        'square' => 'Square (1:1)',
        'custom' => 'Custom Frame',
        _ => role.toUpperCase(),
      };
}
