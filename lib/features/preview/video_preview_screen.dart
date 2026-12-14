import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/bitrate_estimator.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../core/utils/user_facing_messages.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/session_repository.dart';
import '../../platform/camera_api.g.dart';
import '../../platform/camera_bridge.dart';

class VideoPreviewScreen extends ConsumerStatefulWidget {
  const VideoPreviewScreen({super.key, this.sessionId});

  final String? sessionId;

  @override
  ConsumerState<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends ConsumerState<VideoPreviewScreen> {
  CameraPlatformBridge? _bridge;
  RecordingSession? _session;
  List<RecordedOutputItem> _outputs = const [];
  int _selectedOutputIndex = 0;
  PlaybackSessionInfo? _playback;
  bool _isPlaying = false;
  int _seekMs = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bridge = ref.read(cameraBridgeProvider);
    _loadSession();
  }

  Future<void> _loadSession() async {
    final repo = ref.read(sessionRepositoryProvider);
    final session = widget.sessionId != null
        ? await repo.findById(widget.sessionId!)
        : (await repo.listSessions()).firstOrNull;

    if (!mounted) return;
    if (session == null) {
      setState(() {
        _loading = false;
        _error = 'No video selected.';
      });
      return;
    }

    final outputs = SessionRepository.parseOutputs(session.outputsJson);
    setState(() {
      _session = session;
      _outputs = outputs;
      _loading = false;
    });

    if (outputs.isNotEmpty) {
      await _openOutput(0);
    }
  }

  Future<void> _openOutput(int index) async {
    if (index < 0 || index >= _outputs.length) return;
    final bridge = _bridge;
    if (bridge == null) return;
    setState(() {
      _selectedOutputIndex = index;
      _error = null;
      _isPlaying = false;
      _seekMs = 0;
    });
    try {
      await bridge.closePlaybackTexture();
      final info = await bridge.openPlaybackTexture(_outputs[index].filePath);
      if (!mounted) return;
      setState(() => _playback = info);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _playback = null;
        _error = UserFacingMessages.friendlyError(
          'Playback unavailable: $e',
        );
      });
    }
  }

  Future<void> _togglePlay() async {
    final bridge = _bridge;
    if (bridge == null || _playback == null) return;
    final next = !_isPlaying;
    await bridge.setPlaybackPlaying(next);
    if (mounted) setState(() => _isPlaying = next);
  }

  @override
  void dispose() {
    _bridge?.closePlaybackTexture();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final selectedOutput =
        _outputs.isNotEmpty ? _outputs[_selectedOutputIndex] : null;
    final playback = _playback;

    return Scaffold(
      appBar: AppBar(
        title: Text(session?.title ?? 'Watch Video'),
        actions: [
          if (selectedOutput != null)
            IconButton(
              tooltip: 'Share Video',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => ref
                  .read(cameraBridgeProvider)
                  .shareFile(selectedOutput.filePath, 'video/mp4'),
            ),
          if (session != null)
            IconButton(
              tooltip: 'Save Video',
              icon: const Icon(Icons.ios_share_outlined),
              onPressed: () => context.push(
                '${AppRoutes.exportSettings}?sessionId=${session.id}',
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : session == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(CreatorSpacing.s24),
                      child: Text(_error ?? 'Video not found.',
                          style: CreatorTypography.body),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(CreatorSpacing.s16),
                    children: [
                      if (_outputs.length > 1) ...[
                        Wrap(
                          spacing: CreatorSpacing.s8,
                          children: List.generate(_outputs.length, (i) {
                            final out = _outputs[i];
                            return CreatorChip(
                              label:
                                  '${_friendlyRole(out.role)} (${out.width}x${out.height})',
                              selected: i == _selectedOutputIndex,
                              onTap: () => _openOutput(i),
                            );
                          }),
                        ),
                        const SizedBox(height: CreatorSpacing.s12),
                      ],
                      AspectRatio(
                        aspectRatio: (playback != null && playback.height > 0)
                            ? playback.width / playback.height
                            : (selectedOutput != null && selectedOutput.height > 0
                                ? selectedOutput.width / selectedOutput.height
                                : 16 / 9),
                        child: Container(
                          decoration: BoxDecoration(
                            color: CreatorColors.surface,
                            borderRadius:
                                BorderRadius.circular(CreatorSpacing.cardRadius),
                            border: Border.all(color: CreatorColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: playback != null
                              ? Texture(textureId: playback.textureId)
                              : Center(
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.all(CreatorSpacing.s16),
                                    child: Text(
                                      _error ?? 'Video cannot be played right now.',
                                      style: CreatorTypography.caption,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: CreatorSpacing.s12),
                      CreatorCard(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    _isPlaying
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_filled,
                                    size: 36,
                                    color: CreatorColors.accent,
                                  ),
                                  onPressed: playback == null ? null : _togglePlay,
                                ),
                                Expanded(
                                  child: Slider(
                                    value: _seekMs
                                        .toDouble()
                                        .clamp(0.0, (playback?.durationMs ?? 1).toDouble()),
                                    min: 0.0,
                                    max: (playback?.durationMs ?? 1)
                                        .clamp(1, 1 << 30)
                                        .toDouble(),
                                    onChanged: playback == null
                                        ? null
                                        : (v) async {
                                            final ms = v.round();
                                            setState(() => _seekMs = ms);
                                            await ref
                                                .read(cameraBridgeProvider)
                                                .seekPlayback(ms);
                                          },
                                  ),
                                ),
                                Text(
                                  TimecodeFormatter.formatDuration(
                                    Duration(
                                      milliseconds: playback?.durationMs ??
                                          selectedOutput?.durationMs ??
                                          0,
                                    ),
                                  ),
                                  style: CreatorTypography.mono(size: 12),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: CreatorSpacing.s12),
                      CreatorCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Video Details',
                                style: CreatorTypography.title),
                            const SizedBox(height: CreatorSpacing.s8),
                            if (selectedOutput != null) ...[
                              Text(
                                'Resolution: ${selectedOutput.width}x${selectedOutput.height} • ${selectedOutput.codec == 'hevc' ? 'High-Efficiency Video (HEVC)' : 'Standard Video (H.264)'}',
                                style: CreatorTypography.bodySmall,
                              ),
                              Text(
                                'File Size: ${BitrateEstimator.formatBytesCompact(selectedOutput.fileSizeBytes)}',
                                style: CreatorTypography.bodySmall,
                              ),
                            ],
                            Text(
                              'Status: ${session.status == 'finalized' ? 'Ready' : session.status} • Color Look: ${_describeLook(session.lookParamsJson)}',
                              style: CreatorTypography.caption,
                            ),
                            if (session.cropPathJson != null)
                              const Text(
                                'Frame Position History: Saved (follows your live frame adjustments)',
                                style: CreatorTypography.caption,
                              ),
                          ],
                        ),
                      ),
                    ],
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

  String _describeLook(String? raw) {
    if (raw == null || raw.isEmpty) return 'Natural (Original)';
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final id = map['lookId'] ?? 'natural';
      final baked = map['bakeIntoRecording'] == true;
      return '$id (${baked ? 'Saved in video' : 'Editable'})';
    } catch (_) {
      return 'Custom';
    }
  }
}
