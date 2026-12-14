import 'package:flutter/material.dart';
import 'tokens.dart';

enum RecordButtonState { idle, recording, paused }

/// Primary camera record control supporting idle, recording, and paused states.
class CreatorRecordButton extends StatelessWidget {
  const CreatorRecordButton({
    super.key,
    required this.state,
    required this.onPressed,
    this.enabled = true,
    this.tooltip,
  });

  final RecordButtonState state;
  final VoidCallback? onPressed;
  final bool enabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final outerBorderColor = enabled
        ? CreatorColors.textPrimary
        : CreatorColors.textSecondary.withValues(alpha: 0.4);

    final Widget innerShape;
    switch (state) {
      case RecordButtonState.idle:
        innerShape = Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: enabled
                ? CreatorColors.recordRed
                : CreatorColors.recordRed.withValues(alpha: 0.4),
            shape: BoxShape.circle,
          ),
        );
      case RecordButtonState.recording:
        innerShape = Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: CreatorColors.recordRed,
            borderRadius: BorderRadius.circular(6),
          ),
        );
      case RecordButtonState.paused:
        innerShape = Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: CreatorColors.warningAmber,
            borderRadius: BorderRadius.circular(6),
          ),
        );
    }

    final button = Semantics(
      button: true,
      enabled: enabled,
      label: 'Record button (${state.name})',
      child: InkWell(
        onTap: enabled ? onPressed : null,
        customBorder: const CircleBorder(),
        child: Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: outerBorderColor, width: 3),
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: state == RecordButtonState.recording
                ? Duration.zero
                : CreatorMotion.fast,
            switchInCurve: CreatorMotion.curve,
            child: KeyedSubtree(key: ValueKey(state), child: innerShape),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Full-round icon button meeting 48dp minimum touch target.
class CreatorCircleIconButton extends StatelessWidget {
  const CreatorCircleIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isActive = false,
    this.backgroundColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isActive;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: backgroundColor ??
            (isActive ? CreatorColors.accent : CreatorColors.elevated),
        shape: const CircleBorder(
          side: BorderSide(color: CreatorColors.border),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: CreatorSpacing.minTouchTarget,
            height: CreatorSpacing.minTouchTarget,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null
                  ? CreatorColors.textSecondary
                  : CreatorColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
