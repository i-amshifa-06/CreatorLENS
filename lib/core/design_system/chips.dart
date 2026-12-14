import 'package:flutter/material.dart';
import 'tokens.dart';

/// Compact horizontal chip used for resolution, fps, codec, and aspect mode.
class CreatorChip extends StatelessWidget {
  const CreatorChip({
    super.key,
    required this.label,
    this.selected = false,
    this.enabled = true,
    this.disabledReason,
    this.onTap,
    this.leading,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final String? disabledReason;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? CreatorColors.accent
        : (enabled ? CreatorColors.elevated : CreatorColors.surface);
    final border = selected ? CreatorColors.accentActive : CreatorColors.border;
    final fg = enabled
        ? CreatorColors.textPrimary
        : CreatorColors.textSecondary.withValues(alpha: 0.55);

    final chip = InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CreatorSpacing.minTouchTarget,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: CreatorSpacing.s16,
            vertical: CreatorSpacing.s8,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: CreatorSpacing.s8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CreatorTypography.mono(size: 13, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!enabled && disabledReason != null) {
      return Tooltip(message: disabledReason!, child: chip);
    }
    return chip;
  }
}

/// Horizontal mode selector placed above the record button.
class CreatorModeSelector extends StatelessWidget {
  const CreatorModeSelector({
    super.key,
    required this.modes,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> modes;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: CreatorSpacing.s16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(modes.length, (index) {
          final isSelected = index == selectedIndex;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: CreatorSpacing.s4),
            child: InkWell(
              onTap: () => onChanged(index),
              borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: CreatorSpacing.minTouchTarget,
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: CreatorSpacing.s12,
                  vertical: CreatorSpacing.s8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? CreatorColors.elevated
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(
                    CreatorSpacing.pillRadius,
                  ),
                  border: isSelected
                      ? Border.all(color: CreatorColors.accent)
                      : null,
                ),
                child: Text(
                  modes[index],
                  style: CreatorTypography.bodySmall.copyWith(
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? CreatorColors.textPrimary
                        : CreatorColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
