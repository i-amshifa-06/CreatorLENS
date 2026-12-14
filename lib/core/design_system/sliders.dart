import 'package:flutter/material.dart';
import 'tokens.dart';

/// Precision slider for ISO, Shutter, WB, Focus, and Color Grading controls.
class CreatorProSlider extends StatelessWidget {
  const CreatorProSlider({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.enabled = true,
    this.disabledReason,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double>? onChanged;
  final bool enabled;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CreatorTypography.bodySmall.copyWith(
                  color: enabled
                      ? CreatorColors.textPrimary
                      : CreatorColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: CreatorSpacing.s8),
            Text(
              valueLabel,
              style: CreatorTypography.mono(
                size: 13,
                color: enabled
                    ? CreatorColors.accentActive
                    : CreatorColors.textSecondary,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: CreatorColors.accent,
            inactiveTrackColor: CreatorColors.border,
            thumbColor: CreatorColors.textPrimary,
            overlayColor: CreatorColors.accent.withValues(alpha: 0.2),
            trackHeight: 3,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: enabled ? onChanged : null,
          ),
        ),
      ],
    );

    if (!enabled && disabledReason != null) {
      return Tooltip(message: disabledReason!, child: content);
    }
    return content;
  }
}

/// Stepped rotary-style selector dial for discrete pro values (e.g. EV, Zoom, Kelvin).
class CreatorDial extends StatelessWidget {
  const CreatorDial({
    super.key,
    required this.label,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  final String label;
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        SizedBox(
          height: CreatorSpacing.minTouchTarget,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: options.length,
            separatorBuilder: (_, _) => const SizedBox(width: CreatorSpacing.s8),
            itemBuilder: (context, index) {
              final selected = index == selectedIndex;
              return InkWell(
                onTap: () => onChanged(index),
                borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CreatorSpacing.s12,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? CreatorColors.accent
                        : CreatorColors.elevated,
                    borderRadius: BorderRadius.circular(
                      CreatorSpacing.pillRadius,
                    ),
                    border: Border.all(
                      color: selected
                          ? CreatorColors.accentActive
                          : CreatorColors.border,
                    ),
                  ),
                  child: Text(
                    options[index],
                    style: CreatorTypography.mono(size: 13),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Clean dark toggle row meeting 48dp touch height.
class CreatorToggleRow extends StatelessWidget {
  const CreatorToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: CreatorSpacing.minTouchTarget,
      ),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: CreatorTypography.body),
        subtitle: subtitle != null
            ? Text(subtitle!, style: CreatorTypography.caption)
            : null,
        value: value,
        activeTrackColor: CreatorColors.accent,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}
