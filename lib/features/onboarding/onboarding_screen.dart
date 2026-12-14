import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/onboarding_storage.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.crop_free_rounded,
      title: 'Record Both Formats in One Shoot',
      body:
          'Record YouTube (16:9) and Reels & Shorts (9:16) videos at the same time from one shoot with clean, crisp quality.',
    ),
    (
      icon: Icons.tune_rounded,
      title: 'Built for Your Exact Phone',
      body:
          'Every resolution, smoothness level, manual setting, and recording mode is checked on your phone so every option works reliably.',
    ),
    (
      icon: Icons.lock_outline_rounded,
      title: 'Private & Ready to Share',
      body:
          'No watermarks, no ads, no forced branding, and no cloud uploads. Your videos stay strictly on your phone.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_page < _slides.length - 1) {
      _controller.nextPage(
        duration: CreatorMotion.standard,
        curve: CreatorMotion.curve,
      );
    } else {
      await _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    await OnboardingStorage.markCompleted();
    if (!mounted) return;
    context.go(AppRoutes.permissions);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome'),
        actions: [
          TextButton(
            onPressed: _finishOnboarding,
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(CreatorSpacing.s24),
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemCount: _slides.length,
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: CreatorCard(
                          padding: const EdgeInsets.all(CreatorSpacing.s24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                slide.icon,
                                size: 48,
                                color: CreatorColors.accent,
                              ),
                              const SizedBox(height: CreatorSpacing.s16),
                              Text(
                                slide.title,
                                style: CreatorTypography.heading,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: CreatorSpacing.s12),
                              Text(
                                slide.body,
                                style: CreatorTypography.body.copyWith(
                                  color: CreatorColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (index) {
                  final active = index == _page;
                  return Container(
                    width: active ? 20 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(
                      horizontal: CreatorSpacing.s4,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? CreatorColors.accent
                          : CreatorColors.border,
                      borderRadius: BorderRadius.circular(
                        CreatorSpacing.pillRadius,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: CreatorSpacing.s24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _next,
                  child: Text(
                    _page == _slides.length - 1 ? 'Continue' : 'Next',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
