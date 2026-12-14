import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/design_system/tokens.dart';

enum CompositionGridType {
  off('Off'),
  thirds('Rule of Thirds'),
  center('Center Cross'),
  golden('Golden Ratio');

  const CompositionGridType(this.label);
  final String label;
}

class CompositionGridOverlay extends StatelessWidget {
  const CompositionGridOverlay({super.key, required this.gridType});

  final CompositionGridType gridType;

  @override
  Widget build(BuildContext context) {
    if (gridType == CompositionGridType.off) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _GridPainter(gridType),
        size: Size.infinite,
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.gridType);
  final CompositionGridType gridType;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = CreatorColors.textPrimary.withValues(alpha: 0.32)
      ..strokeWidth = 1.0;

    switch (gridType) {
      case CompositionGridType.off:
        break;
      case CompositionGridType.thirds:
        for (final frac in [1 / 3, 2 / 3]) {
          canvas.drawLine(
            Offset(size.width * frac, 0),
            Offset(size.width * frac, size.height),
            paint,
          );
          canvas.drawLine(
            Offset(0, size.height * frac),
            Offset(size.width, size.height * frac),
            paint,
          );
        }
      case CompositionGridType.golden:
        for (final frac in [0.382, 0.618]) {
          canvas.drawLine(
            Offset(size.width * frac, 0),
            Offset(size.width * frac, size.height),
            paint,
          );
          canvas.drawLine(
            Offset(0, size.height * frac),
            Offset(size.width, size.height * frac),
            paint,
          );
        }
      case CompositionGridType.center:
        final cx = size.width / 2;
        final cy = size.height / 2;
        canvas.drawLine(Offset(cx - 18, cy), Offset(cx + 18, cy), paint);
        canvas.drawLine(Offset(cx, cy - 18), Offset(cx, cy + 18), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.gridType != gridType;
}

class HorizonLevelIndicator extends StatelessWidget {
  const HorizonLevelIndicator({super.key, required this.angleDegrees});

  final double angleDegrees;

  @override
  Widget build(BuildContext context) {
    final isLevel = angleDegrees.abs() <= 1.5;
    final color =
        isLevel ? CreatorColors.successGreen : CreatorColors.textPrimary;

    return IgnorePointer(
      child: Center(
        child: Transform.rotate(
          angle: (-angleDegrees.clamp(-45.0, 45.0)) * math.pi / 180.0,
          child: Container(
            width: 92,
            height: 2,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

class HistogramHudWidget extends StatelessWidget {
  const HistogramHudWidget({super.key, required this.bins});

  final List<double> bins;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 112,
        height: 48,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: CreatorColors.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: CreatorColors.border),
        ),
        child: CustomPaint(
          painter: _HistogramPainter(bins),
        ),
      ),
    );
  }
}

class _HistogramPainter extends CustomPainter {
  _HistogramPainter(this.bins);
  final List<double> bins;

  @override
  void paint(Canvas canvas, Size size) {
    if (bins.isEmpty) return;
    final barWidth = size.width / bins.length;
    final paint = Paint()
      ..color = CreatorColors.textPrimary.withValues(alpha: 0.85);
    for (var i = 0; i < bins.length; i++) {
      final h = (bins[i].clamp(0.0, 1.0)) * size.height;
      canvas.drawRect(
        Rect.fromLTWH(i * barWidth, size.height - h, barWidth * 0.82, h),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HistogramPainter oldDelegate) => true;
}

class TapFocusReticle extends StatelessWidget {
  const TapFocusReticle({super.key, required this.normalizedPoint});

  final Offset normalizedPoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final left = (normalizedPoint.dx * constraints.maxWidth - 24)
            .clamp(0.0, (constraints.maxWidth - 48).clamp(0.0, constraints.maxWidth));
        final top = (normalizedPoint.dy * constraints.maxHeight - 24)
            .clamp(0.0, (constraints.maxHeight - 48).clamp(0.0, constraints.maxHeight));
        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              child: IgnorePointer(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: CreatorColors.warningAmber,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Non-recorded UI safe-area guides for Reels/Shorts or YouTube 16:9.
class SafeAreaOverlay extends StatelessWidget {
  const SafeAreaOverlay({super.key, required this.guideKey});

  final String guideKey;

  @override
  Widget build(BuildContext context) {
    if (guideKey == 'off') return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _SafeAreaPainter(guideKey),
        size: Size.infinite,
      ),
    );
  }
}

class _SafeAreaPainter extends CustomPainter {
  _SafeAreaPainter(this.guideKey);
  final String guideKey;

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = CreatorColors.warningAmber.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    if (guideKey == 'reelsShorts') {
      // Safe center framing avoiding top bar, right action column, bottom caption area
      final rect = Rect.fromLTRB(
        size.width * 0.08,
        size.height * 0.14,
        size.width * 0.84,
        size.height * 0.78,
      );
      canvas.drawRect(rect, borderPaint);
      // Right UI stack danger box hint
      final fillDanger = Paint()
        ..color = CreatorColors.recordRed.withValues(alpha: 0.12);
      canvas.drawRect(
        Rect.fromLTRB(
          size.width * 0.85,
          size.height * 0.44,
          size.width,
          size.height * 0.84,
        ),
        fillDanger,
      );
      canvas.drawRect(
        Rect.fromLTRB(0, size.height * 0.80, size.width, size.height),
        fillDanger,
      );
    } else if (guideKey == 'youtube') {
      // Title safe 90% and action safe 93%
      final actionSafe = Rect.fromLTWH(
        size.width * 0.035,
        size.height * 0.035,
        size.width * 0.93,
        size.height * 0.93,
      );
      final titleSafe = Rect.fromLTWH(
        size.width * 0.05,
        size.height * 0.05,
        size.width * 0.90,
        size.height * 0.90,
      );
      canvas.drawRect(actionSafe, borderPaint);
      canvas.drawRect(
        titleSafe,
        borderPaint..color = CreatorColors.accentActive.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SafeAreaPainter oldDelegate) =>
      oldDelegate.guideKey != guideKey;
}

/// Non-recorded teleprompter viewfinder overlay synced to recording state.
class TeleprompterOverlay extends StatefulWidget {
  const TeleprompterOverlay({
    super.key,
    required this.scriptText,
    required this.scrollSpeed,
    required this.fontSize,
    required this.lineHeight,
    required this.mirror,
    required this.opacity,
    required this.isScrolling,
    required this.topOffsetFraction,
    required this.onToggleScrolling,
    required this.onDragFraction,
  });

  final String scriptText;
  final double scrollSpeed;
  final double fontSize;
  final double lineHeight;
  final bool mirror;
  final double opacity;
  final bool isScrolling;
  final double topOffsetFraction;
  final VoidCallback onToggleScrolling;
  final ValueChanged<double> onDragFraction;

  @override
  State<TeleprompterOverlay> createState() => _TeleprompterOverlayState();
}

class _TeleprompterOverlayState extends State<TeleprompterOverlay>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollCtrl = ScrollController();
  late final AnimationController _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTick);
    if (widget.isScrolling) {
      _ticker.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TeleprompterOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScrolling && !_ticker.isAnimating) {
      _ticker.repeat();
    } else if (!widget.isScrolling && _ticker.isAnimating) {
      _ticker.stop();
    }
  }

  void _onTick() {
    if (!widget.isScrolling || !_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (max <= 0) return;
    final next = _scrollCtrl.offset + widget.scrollSpeed * 0.45;
    if (next <= max) {
      _scrollCtrl.jumpTo(next);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final paneW = constraints.maxWidth;
        final paneH = constraints.maxHeight;
        final hInset = paneW < 180 ? 6.0 : 12.0;
        final boxPad = paneW < 180 ? 8.0 : 10.0;
        final topReserve = paneH > 110 ? 36.0 : 4.0;
        final maxBoxH = math.max(52.0, paneH - topReserve - 4.0);
        final boxHeight = math.min(148.0, maxBoxH);
        final maxTop = math.max(topReserve, paneH - boxHeight - 4.0);
        final top = (widget.topOffsetFraction.clamp(0.04, 0.55) * paneH)
            .clamp(topReserve, maxTop);
        final innerW = math.max(0.0, paneW - (hInset + boxPad) * 2);

        final statusWord = widget.isScrolling ? 'PLAYING' : 'PAUSED';
        final statusLine = innerW < 130
            ? statusWord
            : '$statusWord • ${widget.isScrolling ? 'Tap to Pause' : 'Tap to Scroll'}';
        final headerStyle = CreatorTypography.caption.copyWith(
          color: CreatorColors.accentActive,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        );
        final statusStyle = CreatorTypography.caption.copyWith(
          color: widget.isScrolling
              ? CreatorColors.successGreen
              : CreatorColors.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        );

        final scrollBody = SingleChildScrollView(
          controller: _scrollCtrl,
          child: SizedBox(
            width: double.infinity,
            child: Text(
              widget.scriptText,
              softWrap: true,
              style: TextStyle(
                color: CreatorColors.textPrimary,
                fontSize: widget.fontSize,
                height: widget.lineHeight,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );

        return Stack(
          children: [
            Positioned(
              left: hInset,
              right: hInset,
              top: top,
              height: boxHeight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onToggleScrolling,
                onVerticalDragUpdate: (d) {
                  if (paneH <= 0) return;
                  final delta = d.delta.dy / paneH;
                  widget.onDragFraction(
                    (widget.topOffsetFraction + delta).clamp(0.04, 0.55),
                  );
                },
                child: Container(
                  padding: EdgeInsets.all(boxPad),
                  decoration: BoxDecoration(
                    color: CreatorColors.background
                        .withValues(alpha: widget.opacity.clamp(0.2, 0.95)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: widget.isScrolling
                          ? CreatorColors.accent
                          : CreatorColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: innerW >= 240
                                ? Text(
                                    'SCRIPT READER • $statusLine',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: headerStyle,
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'SCRIPT READER',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: headerStyle,
                                      ),
                                      Text(
                                        statusLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: statusStyle,
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            widget.isScrolling
                                ? Icons.pause_circle_outline
                                : Icons.play_circle_outline,
                            size: 16,
                            color: CreatorColors.accentActive,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: widget.mirror
                            ? Transform.flip(
                                flipX: true,
                                child: scrollBody,
                              )
                            : scrollBody,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
