import 'package:flutter/material.dart';
import 'tokens.dart';

enum CapabilitySupportStatus { supported, limited, unsupported, unverified }

class CreatorCard extends StatelessWidget {
  const CreatorCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(CreatorSpacing.s16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CreatorColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
        side: const BorderSide(color: CreatorColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class CreatorCapabilityBadge extends StatelessWidget {
  const CreatorCapabilityBadge({super.key, required this.status});

  final CapabilitySupportStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      CapabilitySupportStatus.supported => ('Supported', CreatorColors.successGreen),
      CapabilitySupportStatus.limited => ('Limited', CreatorColors.warningAmber),
      CapabilitySupportStatus.unsupported => ('Unsupported', CreatorColors.recordRed),
      CapabilitySupportStatus.unverified => ('Unverified', CreatorColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CreatorSpacing.s8,
        vertical: CreatorSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: CreatorTypography.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Banner clearly marking Phase 1 skeleton placeholders as non-functional.
class SkeletonStatusBanner extends StatelessWidget {
  const SkeletonStatusBanner({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CreatorSpacing.s12,
        vertical: CreatorSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: CreatorColors.warningAmber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
        border: Border.all(
          color: CreatorColors.warningAmber.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.construction_rounded,
            size: 16,
            color: CreatorColors.warningAmber,
          ),
          const SizedBox(width: CreatorSpacing.s8),
          Expanded(
            child: Text(
              message,
              style: CreatorTypography.caption.copyWith(
                color: CreatorColors.warningAmber,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<T?> showCreatorBottomSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CreatorColors.surface,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(CreatorSpacing.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: CreatorSpacing.s16),
                  decoration: BoxDecoration(
                    color: CreatorColors.border,
                    borderRadius:
                        BorderRadius.circular(CreatorSpacing.pillRadius),
                  ),
                ),
              ),
              Text(title, style: CreatorTypography.title),
              const SizedBox(height: CreatorSpacing.s16),
              Flexible(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}

void showCreatorToast(
  BuildContext context,
  String message, {
  bool isWarning = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(
          CreatorSpacing.s16,
          CreatorSpacing.s16,
          CreatorSpacing.s16,
          112,
        ),
        duration: const Duration(milliseconds: 2200),
        backgroundColor: CreatorColors.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
          side: BorderSide(
            color: isWarning
                ? CreatorColors.warningAmber
                : CreatorColors.border,
          ),
        ),
        content: Text(message, style: CreatorTypography.bodySmall),
      ),
    );
}
