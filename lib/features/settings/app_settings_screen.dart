import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';

class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  void _showPrivacyModal(BuildContext context) {
    showCreatorBottomSheet<void>(
      context: context,
      title: 'CreatorLENS Privacy Commitment',
      child: const SingleChildScrollView(
        child: Text(
          '• 100% On-Device Processing: Live preview, dual-format video framing, color looks, script reader scrolling, and saving videos happen strictly on your phone.\n\n'
          '• No Video Uploads: Recording and saving videos never send footage, audio, or personal data over the internet.\n\n'
          '• Minimal Access: Only Camera and Microphone (plus Save to Gallery on iOS) are requested when needed.\n\n'
          '• No Ads & No Tracking: Zero ad SDKs or trackers are included.',
          style: CreatorTypography.bodySmall,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(cameraEngineProvider);
    final notifier = ref.read(cameraEngineProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CreatorSpacing.s16),
          children: [
            CreatorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreatorToggleRow(
                    title: 'Apply Colour Look to Recordings',
                    subtitle: engine.colorGrade.bakeIntoRecording
                        ? 'On: recorded videos keep the selected color preset or .cube LUT.'
                        : 'Off: records ungraded original video and keeps color settings for later export.',
                    value: engine.colorGrade.bakeIntoRecording,
                    onChanged: (v) => notifier.applyColorGrade(
                      engine.colorGrade.copyWith(bakeIntoRecording: v),
                    ),
                  ),
                  const Divider(height: CreatorSpacing.s16),
                  CreatorToggleRow(
                    title: 'Remote Shutter (Volume / Bluetooth)',
                    subtitle:
                        'Start or stop recording using your phone volume buttons or a Bluetooth camera remote.',
                    value: engine.remoteShutterEnabled,
                    onChanged: notifier.setRemoteShutterEnabled,
                  ),
                  const Divider(height: CreatorSpacing.s16),
                  const Text('Recording Timer', style: CreatorTypography.body),
                  const SizedBox(height: CreatorSpacing.s8),
                  Wrap(
                    spacing: CreatorSpacing.s8,
                    children: [0, 3, 5, 10].map((sec) {
                      return CreatorChip(
                        label: sec == 0 ? 'Off' : '${sec}s',
                        selected: engine.countdownSeconds == sec,
                        onTap: () => notifier.setCountdownSeconds(sec),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              onTap: () => context.push(AppRoutes.presets),
              child: const Row(
                children: [
                  Icon(Icons.bookmarks_outlined, color: CreatorColors.accent),
                  SizedBox(width: CreatorSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Saved Camera Settings',
                            style: CreatorTypography.title),
                        SizedBox(height: CreatorSpacing.s4),
                        Text(
                          'Save & apply your favorite shoot setups (format, resolution, smoothness, look)',
                          style: CreatorTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: CreatorColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              onTap: () => context.push(AppRoutes.deviceCompat),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, color: CreatorColors.accent),
                  SizedBox(width: CreatorSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Phone Capabilities',
                            style: CreatorTypography.title),
                        SizedBox(height: CreatorSpacing.s4),
                        Text(
                          'Check which cameras, video formats, and dual recording options your phone supports',
                          style: CreatorTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: CreatorColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              onTap: () => context.push(AppRoutes.permissions),
              child: const Row(
                children: [
                  Icon(Icons.security_outlined, color: CreatorColors.accent),
                  SizedBox(width: CreatorSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('App Permissions', style: CreatorTypography.title),
                        SizedBox(height: CreatorSpacing.s4),
                        Text(
                          'Camera, microphone, and gallery save access',
                          style: CreatorTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: CreatorColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              onTap: () => _showPrivacyModal(context),
              child: const Row(
                children: [
                  Icon(Icons.privacy_tip_outlined, color: CreatorColors.accent),
                  SizedBox(width: CreatorSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Privacy Policy (100% On-Device)',
                            style: CreatorTypography.title),
                        SizedBox(height: CreatorSpacing.s4),
                        Text(
                          'All recording stays on your phone. No ads, no tracking, no uploads.',
                          style: CreatorTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: CreatorColors.textSecondary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
