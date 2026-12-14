import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/tokens.dart';
import '../../core/utils/onboarding_storage.dart';
import '../../platform/camera_api.g.dart';

/// Stage 2 Flutter Animated Splash:
/// Plays the official CreatorLENS MP4 once on pure black, runs startup checks
/// concurrently, holds the final frame if initialization is still running, and
/// routes once to Onboarding, Permissions, or Camera.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.fallbackHoldDuration = const Duration(milliseconds: 900),
    this.maxSplashDuration = const Duration(seconds: 8),
  });

  final Duration fallbackHoldDuration;
  final Duration maxSplashDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with WidgetsBindingObserver {
  static const String _iconAsset = 'assets/branding/creatorlens_icon.png';
  static const String _videoAsset = 'assets/branding/creatorlens_splash.mp4';

  VideoPlayerController? _controller;
  Timer? _fallbackTimer;
  Timer? _maxTimeoutTimer;

  bool _videoInitialized = false;
  bool _animationDone = false;
  bool _startupReady = false;
  bool _navigated = false;

  bool _onboardingCompleted = false;
  PermissionState _cameraPermission = PermissionState.denied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _maxTimeoutTimer = Timer(widget.maxSplashDuration, () {
      _animationDone = true;
      _tryNavigate();
    });
    _initVideo();
    _initStartup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fallbackTimer?.cancel();
    _maxTimeoutTimer?.cancel();
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onVideoTick);
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !_videoInitialized || _navigated) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (controller.value.isPlaying) {
        controller.pause();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_animationDone && !controller.value.isPlaying) {
        controller.play();
      }
    }
  }

  Future<void> _initVideo() async {
    try {
      final controller = VideoPlayerController.asset(_videoAsset);
      _controller = controller;
      await controller.initialize();
      if (!mounted || _navigated) {
        await controller.dispose();
        return;
      }
      await controller.setVolume(0.0);
      await controller.setLooping(false);
      controller.addListener(_onVideoTick);
      setState(() => _videoInitialized = true);
      await controller.play();
    } catch (_) {
      _startStaticFallback();
    }
  }

  void _startStaticFallback() {
    if (!mounted || _animationDone) return;
    setState(() => _videoInitialized = false);
    _fallbackTimer?.cancel();
    _fallbackTimer = Timer(widget.fallbackHoldDuration, () {
      _animationDone = true;
      _tryNavigate();
    });
  }

  void _onVideoTick() {
    final controller = _controller;
    if (controller == null || !_videoInitialized || _animationDone) return;
    final v = controller.value;
    if (v.hasError) {
      _startStaticFallback();
      return;
    }
    final duration = v.duration;
    if (v.isCompleted ||
        (duration > Duration.zero &&
            !v.isPlaying &&
            v.position >= duration - const Duration(milliseconds: 250))) {
      _animationDone = true;
      _tryNavigate();
    }
  }

  Future<void> _initStartup() async {
    try {
      final completed = await OnboardingStorage.isCompleted();
      final perms = await ref.read(cameraBridgeProvider).checkPermissions();
      _onboardingCompleted = completed;
      _cameraPermission = perms.camera;
    } catch (_) {
      _onboardingCompleted = false;
      _cameraPermission = PermissionState.denied;
    } finally {
      if (mounted) {
        _startupReady = true;
        _tryNavigate();
      }
    }
  }

  void _tryNavigate() {
    if (!mounted || _navigated || !_animationDone || !_startupReady) return;
    _navigated = true;
    _maxTimeoutTimer?.cancel();
    _fallbackTimer?.cancel();

    if (!_onboardingCompleted) {
      context.go(AppRoutes.onboarding);
    } else if (_cameraPermission != PermissionState.granted) {
      context.go(AppRoutes.permissions);
    } else {
      context.go(AppRoutes.camera);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final showVideo = _videoInitialized &&
        controller != null &&
        controller.value.isInitialized;
    final aspectRatio = (showVideo && controller.value.aspectRatio > 0)
        ? controller.value.aspectRatio
        : (478.0 / 850.0);

    return Scaffold(
      backgroundColor: CreatorColors.background,
      body: ColoredBox(
        color: CreatorColors.background,
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: showVideo
                ? AspectRatio(
                    key: const ValueKey('splash_video'),
                    aspectRatio: aspectRatio,
                    child: VideoPlayer(controller),
                  )
                : Image.asset(
                    _iconAsset,
                    key: const ValueKey('splash_static_fallback'),
                    width: 168,
                    height: 168,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
          ),
        ),
      ),
    );
  }
}
