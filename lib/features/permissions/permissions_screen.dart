import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';
import '../../platform/camera_api.g.dart';

class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionsProvider.notifier).refresh();
    }
  }

  Future<void> _handleAllowTap(
    BuildContext context,
    PermissionState currentState, {
    required bool isGallery,
  }) async {
    if (currentState == PermissionState.granted) return;
    if (currentState == PermissionState.permanentlyDenied ||
        currentState == PermissionState.restricted) {
      showCreatorToast(
        context,
        'Permission is turned off. Tap Open App Settings below to allow access.',
        isWarning: true,
      );
      return;
    }
    if (isGallery) {
      await ref.read(permissionsProvider.notifier).refresh();
      if (!context.mounted) return;
      final refreshed = ref.read(permissionsProvider).asData?.value;
      if (refreshed?.photosAddOnly != PermissionState.granted) {
        showCreatorToast(
          context,
          'Gallery permission is requested when saving to Photos, or allow it in App Settings.',
          isWarning: true,
        );
      }
      return;
    }
    final updated =
        await ref.read(permissionsProvider.notifier).requestCameraAndMic();
    if (!context.mounted) return;
    if (updated.camera == PermissionState.permanentlyDenied ||
        updated.microphone == PermissionState.permanentlyDenied) {
      showCreatorToast(
        context,
        'Permission is turned off. Tap Open App Settings below to allow it.',
        isWarning: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final permsAsync = ref.watch(permissionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: SafeArea(
        child: permsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(CreatorSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonStatusBanner(
                  message: 'Unable to check app permissions right now: $error',
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.camera),
                  child: const Text('Continue to Camera'),
                ),
              ],
            ),
          ),
          data: (perms) {
            final anyPermanentlyDenied =
                perms.camera == PermissionState.permanentlyDenied ||
                    perms.microphone == PermissionState.permanentlyDenied ||
                    perms.photosAddOnly == PermissionState.permanentlyDenied;
            final cameraGranted = perms.camera == PermissionState.granted;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(CreatorSpacing.s16),
                    children: [
                      const Text(
                        'CreatorLENS asks for access only when it is needed.',
                        style: CreatorTypography.heading,
                      ),
                      const SizedBox(height: CreatorSpacing.s16),
                      _PermissionTile(
                        icon: Icons.camera_alt_outlined,
                        title: 'Camera',
                        reason:
                            'CREATORLENS needs camera access to show the live preview and record videos.',
                        state: perms.camera,
                        onAllow: () => _handleAllowTap(
                          context,
                          perms.camera,
                          isGallery: false,
                        ),
                      ),
                      const SizedBox(height: CreatorSpacing.s12),
                      _PermissionTile(
                        icon: Icons.mic_none_rounded,
                        title: 'Microphone',
                        reason:
                            'CREATORLENS needs microphone access to record sound and display live audio levels.',
                        state: perms.microphone,
                        onAllow: () => _handleAllowTap(
                          context,
                          perms.microphone,
                          isGallery: false,
                        ),
                      ),
                      const SizedBox(height: CreatorSpacing.s12),
                      _PermissionTile(
                        icon: Icons.photo_library_outlined,
                        title: 'Save to Gallery',
                        reason:
                            'Saves your finished videos to your phone gallery without browsing your existing photos.',
                        state: perms.photosAddOnly,
                        onAllow: () => _handleAllowTap(
                          context,
                          perms.photosAddOnly,
                          isGallery: true,
                        ),
                      ),
                      if (anyPermanentlyDenied) ...[
                        const SizedBox(height: CreatorSpacing.s16),
                        const SkeletonStatusBanner(
                          message:
                              'CREATORLENS needs camera and microphone access to record videos. Please enable access in your phone settings.',
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(CreatorSpacing.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!cameraGranted)
                        ElevatedButton(
                          onPressed: () async {
                            final updated = await ref
                                .read(permissionsProvider.notifier)
                                .requestCameraAndMic();
                            if (!context.mounted) return;
                            if (updated.camera == PermissionState.granted) {
                              context.go(AppRoutes.camera);
                            } else if (updated.camera ==
                                PermissionState.permanentlyDenied) {
                              showCreatorToast(
                                context,
                                'Camera permission is off. Tap Open App Settings below to allow it.',
                                isWarning: true,
                              );
                            }
                          },
                          child: const Text('Allow Camera & Microphone'),
                        ),
                      if (anyPermanentlyDenied) ...[
                        const SizedBox(height: CreatorSpacing.s12),
                        OutlinedButton.icon(
                          onPressed: () => ref
                              .read(permissionsProvider.notifier)
                              .openSettings(),
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Open App Settings'),
                        ),
                      ],
                      const SizedBox(height: CreatorSpacing.s12),
                      OutlinedButton(
                        onPressed: () => context.go(AppRoutes.camera),
                        child: Text(
                          cameraGranted
                              ? 'Continue to Camera'
                              : 'Open Camera Screen',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.reason,
    required this.state,
    required this.onAllow,
  });

  final IconData icon;
  final String title;
  final String reason;
  final PermissionState state;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final isGranted = state == PermissionState.granted;
    return CreatorCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: CreatorColors.accent, size: 24),
          const SizedBox(width: CreatorSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: CreatorTypography.title),
                    ),
                    _PermissionStateChip(
                      isGranted: isGranted,
                      onAllow: onAllow,
                    ),
                  ],
                ),
                const SizedBox(height: CreatorSpacing.s4),
                Text(
                  reason,
                  style: CreatorTypography.bodySmall.copyWith(
                    color: CreatorColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionStateChip extends StatelessWidget {
  const _PermissionStateChip({
    required this.isGranted,
    required this.onAllow,
  });

  final bool isGranted;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    if (isGranted) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: CreatorSpacing.s12,
          vertical: CreatorSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: CreatorColors.successGreen.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
          border: Border.all(
            color: CreatorColors.successGreen.withValues(alpha: 0.55),
          ),
        ),
        child: Text(
          'Allowed',
          style: CreatorTypography.caption.copyWith(
            color: CreatorColors.successGreen,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onAllow,
        borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(
            horizontal: CreatorSpacing.s12,
            vertical: CreatorSpacing.s4,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: CreatorColors.accent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
            border: Border.all(color: CreatorColors.accent),
          ),
          child: Text(
            'Allow',
            style: CreatorTypography.caption.copyWith(
              color: CreatorColors.accentActive,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
