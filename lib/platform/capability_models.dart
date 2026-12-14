import '../../core/design_system/design_system.dart';
import 'camera_api.g.dart';

class CapabilityReportItem {
  const CapabilityReportItem({
    required this.title,
    required this.detail,
    required this.status,
  });

  final String title;
  final String detail;
  final CapabilitySupportStatus status;
}

/// Evaluates raw native DeviceCapabilities into UI-ready compatibility rows
/// and estimates candidate dual-recording tier prior to Phase 6 dry-run.
abstract final class CapabilityEvaluator {
  static DualRecordingTier recommendTierFromProbe(
    DeviceCapabilities capabilities,
  ) {
    if (capabilities.lenses.isEmpty || capabilities.videoEncoders.isEmpty) {
      return DualRecordingTier.tierD;
    }

    final hwEncoders = capabilities.videoEncoders
        .where((e) => e.isHardwareAccelerated)
        .toList();
    if (hwEncoders.isEmpty) {
      return DualRecordingTier.tierC;
    }

    final maxConcurrent = hwEncoders
        .map((e) => e.maxConcurrentInstances)
        .fold<int>(0, (prev, el) => el > prev ? el : prev);

    final supports4kVideo = capabilities.lenses.any(
      (lens) => lens.supportedVideoSizes.any(
        (s) => s.width >= 3840 && s.height >= 2160,
      ),
    );
    final supports1080pVideo = capabilities.lenses.any(
      (lens) => lens.supportedVideoSizes.any(
        (s) => s.width >= 1920 && s.height >= 1080,
      ),
    );
    final encoderSupports4k = hwEncoders.any(
      (e) => e.maxWidth >= 3840 && e.maxHeight >= 2160,
    );

    if (maxConcurrent >= 2 && supports4kVideo && encoderSupports4k) {
      return DualRecordingTier.tierA;
    }
    if (maxConcurrent >= 2 && supports1080pVideo) {
      return DualRecordingTier.tierB;
    }
    if (supports1080pVideo) {
      return DualRecordingTier.tierC;
    }
    return DualRecordingTier.tierD;
  }

  static List<CapabilityReportItem> buildReport(
    DeviceCapabilities capabilities,
  ) {
    final items = <CapabilityReportItem>[];

    // 1. Dual-recording tier (unverified until Phase 6 dry run)
    final tierLabel = switch (capabilities.probedDualTier) {
      DualRecordingTier.tierA => 'Best: Ultra HD (4K) + Full HD (1080x1920)',
      DualRecordingTier.tierB => 'Standard: Full HD (1080p) + Reels/Shorts (608x1080)',
      DualRecordingTier.tierC => 'Post-Save: Second format saved after stopping',
      DualRecordingTier.tierD => 'Single Format Only',
      DualRecordingTier.unverified => 'Not Checked Yet',
    };
    items.add(
      CapabilityReportItem(
        title: 'Record Both Formats ($tierLabel)',
        detail: capabilities.dualTierVerifiedByDryRun
            ? capabilities.dualTierReason
            : 'Run Camera Compatibility Check to confirm simultaneous dual recording.',
        status: capabilities.dualTierVerifiedByDryRun
            ? (capabilities.probedDualTier == DualRecordingTier.tierD
                ? CapabilitySupportStatus.limited
                : CapabilitySupportStatus.supported)
            : CapabilitySupportStatus.unverified,
      ),
    );

    // 2. Lenses
    final rearLenses = capabilities.lenses
        .where((l) => l.facing == LensFacing.back)
        .toList();
    final frontLenses = capabilities.lenses
        .where((l) => l.facing == LensFacing.front)
        .toList();
    items.add(
      CapabilityReportItem(
        title: 'Camera Lenses (${capabilities.lenses.length} found)',
        detail: capabilities.lenses.isEmpty
            ? 'No camera lenses detected on this phone.'
            : 'Back cameras: ${rearLenses.length}, Front cameras: ${frontLenses.length}',
        status: capabilities.lenses.isEmpty
            ? CapabilitySupportStatus.unsupported
            : CapabilitySupportStatus.supported,
      ),
    );

    // 3. 4K / 60 fps support
    final has4k = capabilities.lenses.any(
      (l) => l.supportedVideoSizes.any((s) => s.width >= 3840 && s.height >= 2160),
    );
    final has60fps = capabilities.lenses.any(
      (l) => l.supportedFpsRanges.any((r) => r.maxFps >= 60),
    );
    items.add(
      CapabilityReportItem(
        title: 'Ultra HD (4K) & Smooth (60 FPS) Video',
        detail: 'Ultra HD (4K): ${has4k ? 'Supported' : 'Not supported'} • Smooth (60 FPS): ${has60fps ? 'Supported' : 'Not supported'}',
        status: (has4k && has60fps)
            ? CapabilitySupportStatus.supported
            : (has4k || has60fps)
                ? CapabilitySupportStatus.limited
                : CapabilitySupportStatus.unsupported,
      ),
    );

    // 4. Video Format Support
    final hwHevc = capabilities.videoEncoders.any(
      (e) => e.isHardwareAccelerated && e.mimeType == 'video/hevc',
    );
    final hwAvc = capabilities.videoEncoders.any(
      (e) => e.isHardwareAccelerated && e.mimeType == 'video/avc',
    );
    items.add(
      CapabilityReportItem(
        title: 'Video Format Support',
        detail: 'Standard Video (H.264): ${hwAvc ? 'Supported' : 'Unavailable'} • High-Efficiency Video (HEVC): ${hwHevc ? 'Supported' : 'Unavailable'}',
        status: (hwHevc && hwAvc)
            ? CapabilitySupportStatus.supported
            : (hwAvc || hwHevc)
                ? CapabilitySupportStatus.limited
                : CapabilitySupportStatus.unsupported,
      ),
    );

    // 5. Manual Controls
    final manualExposure =
        capabilities.lenses.any((l) => l.supportsManualExposure);
    final manualFocus = capabilities.lenses.any((l) => l.supportsManualFocus);
    items.add(
      CapabilityReportItem(
        title: 'Light Sensitivity, Speed & Focus Control',
        detail:
            'Manual Light & Speed: ${manualExposure ? 'Supported' : 'Not supported'} • Focus Control: ${manualFocus ? 'Supported' : 'Not supported'}',
        status: (manualExposure && manualFocus)
            ? CapabilitySupportStatus.supported
            : (manualExposure || manualFocus)
                ? CapabilitySupportStatus.limited
                : CapabilitySupportStatus.unsupported,
      ),
    );

    // 6. Stabilization
    final ois = capabilities.lenses.any((l) => l.supportsOis);
    final eis = capabilities.lenses.any((l) => l.supportsEis);
    items.add(
      CapabilityReportItem(
        title: 'Reduce Camera Shake (Stabilization)',
        detail: 'Optical Stabilization: ${ois ? 'Supported' : 'No'} • Electronic Stabilization: ${eis ? 'Supported' : 'No'}',
        status: (ois || eis)
            ? CapabilitySupportStatus.supported
            : CapabilitySupportStatus.unsupported,
      ),
    );

    // 7. HDR / Apple Log
    final hdr10 = capabilities.lenses.any((l) => l.supportsHdr10Bit);
    final appleLog = capabilities.lenses.any((l) => l.supportsAppleLog);
    items.add(
      CapabilityReportItem(
        title: 'HDR Video Support',
        detail: (hdr10 || appleLog)
            ? 'Phone supports ${[if (hdr10) '10-bit HDR', if (appleLog) 'Apple Log'].join(' & ')}.'
            : 'Not supported by this phone.',
        status: (hdr10 || appleLog)
            ? CapabilitySupportStatus.limited
            : CapabilitySupportStatus.unsupported,
      ),
    );

    // 8. Microphones & Audio Inputs
    items.add(
      CapabilityReportItem(
        title: 'Microphones & Audio (${capabilities.audioInputs.length})',
        detail: capabilities.audioInputs.isEmpty
            ? 'No microphones detected.'
            : capabilities.audioInputs.map((a) => a.name).join(', '),
        status: capabilities.audioInputs.isEmpty
            ? CapabilitySupportStatus.unsupported
            : CapabilitySupportStatus.supported,
      ),
    );

    return items;
  }
}
