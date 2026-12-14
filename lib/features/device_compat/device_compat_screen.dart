import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import '../../platform/camera_api.g.dart';
import '../../platform/capability_models.dart';

class DeviceCompatScreen extends ConsumerStatefulWidget {
  const DeviceCompatScreen({super.key});

  @override
  ConsumerState<DeviceCompatScreen> createState() => _DeviceCompatScreenState();
}

class _DeviceCompatScreenState extends ConsumerState<DeviceCompatScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(cameraEngineProvider).capabilities == null) {
        ref.read(cameraEngineProvider.notifier).refreshProbeOnly();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(cameraEngineProvider);
    final caps = engine.capabilities;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Phone Capabilities'),
        actions: [
          IconButton(
            tooltip: 'Refresh Phone Check',
            onPressed: engine.isInitializing
                ? null
                : () => ref.read(cameraEngineProvider.notifier).refreshProbeOnly(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: caps == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(CreatorSpacing.s24),
                  child: engine.isInitializing
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              engine.errorMessage ??
                                  'Tap below to check what cameras and video quality options your phone supports.',
                              style: CreatorTypography.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: CreatorSpacing.s16),
                            ElevatedButton(
                              onPressed: () => ref
                                  .read(cameraEngineProvider.notifier)
                                  .refreshProbeOnly(),
                              child: const Text('Check My Phone'),
                            ),
                          ],
                        ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(CreatorSpacing.s16),
                children: [
                  CreatorCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(caps.deviceModel, style: CreatorTypography.title),
                        const SizedBox(height: CreatorSpacing.s4),
                        Text(
                          '${caps.osVersion} • App v${caps.appVersion} (${caps.platform})',
                          style: CreatorTypography.caption,
                        ),
                        const SizedBox(height: CreatorSpacing.s12),
                        ElevatedButton.icon(
                          onPressed: engine.isRunningDryRun
                              ? null
                              : () => ref
                                  .read(cameraEngineProvider.notifier)
                                  .runDualDryRun(),
                          icon: const Icon(Icons.verified_outlined),
                          label: Text(
                            engine.isRunningDryRun
                                ? 'Checking Both Formats...'
                                : (engine.isDualVerified
                                    ? 'Re-run Camera Compatibility Check'
                                    : 'Run Camera Compatibility Check'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CreatorSpacing.s16),
                  ...CapabilityEvaluator.buildReport(caps).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: CreatorSpacing.s12),
                      child: CreatorCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.title, style: CreatorTypography.title),
                                  const SizedBox(height: CreatorSpacing.s4),
                                  Text(item.detail, style: CreatorTypography.caption),
                                ],
                              ),
                            ),
                            const SizedBox(width: CreatorSpacing.s8),
                            CreatorCapabilityBadge(status: item.status),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (caps.lenses.isNotEmpty) ...[
                    const SizedBox(height: CreatorSpacing.s8),
                    const Text("Your Phone's Cameras", style: CreatorTypography.title),
                    const SizedBox(height: CreatorSpacing.s8),
                    ...caps.lenses.map(
                      (lens) => Padding(
                        padding: const EdgeInsets.only(bottom: CreatorSpacing.s8),
                        child: CreatorCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Camera ${lens.id} • ${_friendlyLensLabel(lens)}',
                                style: CreatorTypography.bodySmall.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: CreatorSpacing.s4),
                              Text(
                                'Video Sizes: ${lens.supportedVideoSizes.take(4).map((s) => '${s.width}x${s.height}').join(', ')}\n'
                                'Zoom Range: ${lens.zoomRange.min.toStringAsFixed(1)}x–${lens.zoomRange.max.toStringAsFixed(1)}x • '
                                'Optical Stabilization: ${lens.supportsOis ? 'Yes' : 'No'} • '
                                'Electronic Stabilization: ${lens.supportsEis ? 'Yes' : 'No'}',
                                style: CreatorTypography.caption,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (caps.probeNotes.isNotEmpty) ...[
                    const SizedBox(height: CreatorSpacing.s8),
                    SkeletonStatusBanner(
                      message: 'Check notes: ${caps.probeNotes.join(' | ')}',
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  static String _friendlyLensLabel(CameraLensInfo lens) {
    final facing = switch (lens.facing) {
      LensFacing.back => 'Rear Camera',
      LensFacing.front => 'Front Camera',
      LensFacing.external => 'External Camera',
    };
    final type = switch (lens.lensType) {
      LensType.ultraWide => 'Ultra-Wide',
      LensType.wide => 'Main',
      LensType.telephoto => 'Zoom',
      LensType.unknown => 'Standard',
    };
    return '$facing • $type';
  }
}
