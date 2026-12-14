import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/bitrate_estimator.dart';
import '../../core/utils/user_facing_messages.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/session_repository.dart';
import '../../features/color_grading/built_in_looks.dart';
import '../../platform/camera_api.g.dart';

class ExportSettingsScreen extends ConsumerStatefulWidget {
  const ExportSettingsScreen({super.key, this.sessionId});

  final String? sessionId;

  @override
  ConsumerState<ExportSettingsScreen> createState() =>
      _ExportSettingsScreenState();
}

class _ExportSettingsScreenState extends ConsumerState<ExportSettingsScreen> {
  RecordingSession? _session;
  List<RecordedOutputItem> _outputs = const [];
  int _selectedOutputIndex = 0;

  bool _copyBitExact = true;
  bool _applyLook = false;
  VideoCodecType _codec = VideoCodecType.h264;
  int _bitrateMbps = 20;
  bool _saveToGallery = true;

  bool _loading = true;
  bool _isExporting = false;
  double? _progress;
  RecordedFileOutput? _exportedResult;
  String? _error;
  StreamSubscription<CameraEvent>? _eventSub;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _eventSub = ref.read(cameraBridgeProvider).events.listen((event) {
      if (!mounted) return;
      if (event.type == CameraEventType.postExportProgress) {
        setState(() => _progress = event.exportProgress ?? 0.0);
      } else if (event.type == CameraEventType.postExportFailed) {
        setState(() {
          _isExporting = false;
          _progress = null;
          _error = event.message.isNotEmpty
              ? UserFacingMessages.friendlyError(event.message)
              : 'Unable to save the video. Please check your phone storage and try again.';
        });
      }
    });
  }

  Future<void> _loadSession() async {
    final repo = ref.read(sessionRepositoryProvider);
    final session = widget.sessionId != null
        ? await repo.findById(widget.sessionId!)
        : (await repo.listSessions()).firstOrNull;
    if (!mounted) return;
    final outputs = session != null
        ? SessionRepository.parseOutputs(session.outputsJson)
        : const <RecordedOutputItem>[];
    setState(() {
      _session = session;
      _outputs = outputs;
      _loading = false;
    });
  }

  Future<ColorGradeState> _resolveSessionLook(RecordingSession? session) async {
    final raw = session?.lookParamsJson;
    if (raw == null || raw.isEmpty) {
      return ref.read(cameraEngineProvider).colorGrade;
    }
    try {
      final decoded = ColorGradeState.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return await ref.read(lutStorageProvider).loadGradeWithLutBytes(
            decoded,
            fallbackLutPath: session?.lutPath,
          );
    } catch (_) {
      return const ColorGradeState();
    }
  }

  Future<void> _startExport() async {
    final session = _session;
    if (session == null || _outputs.isEmpty || _isExporting) return;
    final source = _outputs[_selectedOutputIndex];
    final look = await _resolveSessionLook(session);

    setState(() {
      _isExporting = true;
      _progress = 0.0;
      _error = null;
      _exportedResult = null;
    });

    try {
      final result = await ref.read(cameraBridgeProvider).exportVideo(
            ExportVideoRequest(
              sessionId: session.id,
              sourceFilePath: source.filePath,
              outputFileName:
                  'CreatorLENS_Export_${session.id}_${source.role}.mp4',
              copyBitExact: _copyBitExact && !_applyLook,
              applyLook: _applyLook,
              look: look.toPigeon(),
              targetWidth: source.width,
              targetHeight: source.height,
              videoBitrateBps: _bitrateMbps * 1000 * 1000,
              codec: _codec,
              saveToGallery: _saveToGallery,
            ),
          );
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _progress = null;
        _exportedResult = result;
      });
      showCreatorToast(context, 'Video saved (${result.width}x${result.height}).');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _progress = null;
        _error = UserFacingMessages.friendlyError(e.toString());
      });
    }
  }

  Future<void> _cancelExport() async {
    await ref.read(cameraBridgeProvider).cancelExport();
    if (!mounted) return;
    setState(() {
      _isExporting = false;
      _progress = null;
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;

    return Scaffold(
      appBar: AppBar(title: const Text('Save Video')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : session == null || _outputs.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(CreatorSpacing.s24),
                      child: Text(
                        'Record a video first, then open Save Video from My Videos.',
                        style: CreatorTypography.body,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(CreatorSpacing.s16),
                    children: [
                      const Text('Choose Video Version',
                          style: CreatorTypography.title),
                      const SizedBox(height: CreatorSpacing.s8),
                      Wrap(
                        spacing: CreatorSpacing.s8,
                        children: List.generate(_outputs.length, (i) {
                          final o = _outputs[i];
                          return CreatorChip(
                            label: '${_friendlyRole(o.role)} (${o.width}x${o.height})',
                            selected: i == _selectedOutputIndex,
                            onTap: _isExporting
                                ? null
                                : () => setState(() => _selectedOutputIndex = i),
                          );
                        }),
                      ),
                      const SizedBox(height: CreatorSpacing.s16),
                      CreatorCard(
                        child: Column(
                          children: [
                            CreatorToggleRow(
                              title: 'Fast Original Copy (No Quality Loss)',
                              subtitle:
                                  'Saves the original recording right away without changing color or video format.',
                              value: _copyBitExact && !_applyLook,
                              enabled: !_isExporting && !_applyLook,
                              onChanged: (v) => setState(() => _copyBitExact = v),
                            ),
                            CreatorToggleRow(
                              title: 'Apply Saved Color Look',
                              subtitle:
                                  'Applies your chosen color adjustments directly to the saved video.',
                              value: _applyLook,
                              enabled: !_isExporting,
                              onChanged: (v) => setState(() {
                                _applyLook = v;
                                if (v) _copyBitExact = false;
                              }),
                            ),
                            CreatorToggleRow(
                              title: 'Save Video to Phone Gallery',
                              subtitle: 'No watermark. No CreatorLENS logo.',
                              value: _saveToGallery,
                              enabled: !_isExporting,
                              onChanged: (v) => setState(() => _saveToGallery = v),
                            ),
                          ],
                        ),
                      ),
                      if (!_copyBitExact || _applyLook) ...[
                        const SizedBox(height: CreatorSpacing.s12),
                        CreatorCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('Video Quality Options',
                                  style: CreatorTypography.title),
                              const SizedBox(height: CreatorSpacing.s8),
                              Wrap(
                                spacing: CreatorSpacing.s8,
                                children: VideoCodecType.values.map((c) {
                                  final codecLabel = switch (c) {
                                    VideoCodecType.h264 => 'Standard Video (H.264)',
                                    VideoCodecType.hevc =>
                                      'High-Efficiency Video (HEVC)',
                                  };
                                  return CreatorChip(
                                    label: codecLabel,
                                    selected: _codec == c,
                                    onTap: _isExporting
                                        ? null
                                        : () => setState(() => _codec = c),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: CreatorSpacing.s12),
                              CreatorProSlider(
                                label: 'Video Quality Level',
                                valueLabel: '$_bitrateMbps Mbps',
                                value: _bitrateMbps.toDouble(),
                                min: 5,
                                max: 60,
                                enabled: !_isExporting,
                                onChanged: (v) =>
                                    setState(() => _bitrateMbps = v.round()),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: CreatorSpacing.s16),
                      if (_isExporting) ...[
                        CreatorCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Saving Video: ${((_progress ?? 0) * 100).round()}%',
                                style: CreatorTypography.title,
                              ),
                              const SizedBox(height: CreatorSpacing.s8),
                              LinearProgressIndicator(
                                value: _progress,
                                color: CreatorColors.accent,
                              ),
                              const SizedBox(height: CreatorSpacing.s8),
                              OutlinedButton(
                                onPressed: _cancelExport,
                                child: const Text('Cancel Saving'),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        ElevatedButton.icon(
                          onPressed: _startExport,
                          icon: const Icon(Icons.download_done_rounded),
                          label: Text(
                            (_copyBitExact && !_applyLook)
                                ? 'Save Original Video'
                                : 'Apply & Save Video',
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: CreatorSpacing.s12),
                        Text(
                          _error!,
                          style: CreatorTypography.caption
                              .copyWith(color: CreatorColors.recordRed),
                        ),
                      ],
                      if (_exportedResult != null) ...[
                        const SizedBox(height: CreatorSpacing.s12),
                        CreatorCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Video Saved',
                                  style: CreatorTypography.title),
                              const SizedBox(height: CreatorSpacing.s4),
                              Text(
                                'Saved to: ${_exportedResult!.filePath}\n'
                                'File Size: ${BitrateEstimator.formatBytesCompact(_exportedResult!.fileSizeBytes)}',
                                style: CreatorTypography.caption,
                              ),
                              const SizedBox(height: CreatorSpacing.s8),
                              OutlinedButton.icon(
                                onPressed: () => ref
                                    .read(cameraBridgeProvider)
                                    .shareFile(_exportedResult!.filePath, 'video/mp4'),
                                icon: const Icon(Icons.share_outlined),
                                label: const Text('Share Saved Video'),
                              ),
                            ],
                          ),
                        ),
                      ],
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
}
