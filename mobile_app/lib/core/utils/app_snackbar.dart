import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum SnackBarType {
  info,
  success,
  error,
}

/// Centralized utility for presenting clean, premium floating SnackBars
/// matching OmniDoc AI's Executive Precision aesthetic.
class AppSnackBar {
  AppSnackBar._();

  /// Displays a floating SnackBar with a custom [message] and styling based on [type].
  static void show(
    BuildContext context,
    String message, {
    SnackBarType type = SnackBarType.info,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    final IconData iconData;
    final Color iconColor;

    switch (type) {
      case SnackBarType.success:
        iconData = Icons.check_circle_rounded;
        iconColor = AppColors.secondaryContainer;
        break;
      case SnackBarType.error:
        iconData = Icons.error_outline_rounded;
        iconColor = const Color(0xFFFFB4AB);
        break;
      case SnackBarType.info:
        iconData = Icons.info_outline_rounded;
        iconColor = AppColors.primaryFixedDim;
        break;
    }

    final effectiveDuration = duration ??
        (type == SnackBarType.error
            ? const Duration(seconds: 4)
            : const Duration(milliseconds: 2500));

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primary,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: effectiveDuration,
        content: Row(
          children: [
            Icon(
              iconData,
              size: 20,
              color: iconColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: AppTypography.bodyMd.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: AppColors.secondaryContainer,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  /// Shorthand to display a success SnackBar (Emerald checkmark badge).
  static void showSuccess(
    BuildContext context,
    String message, {
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message,
      type: SnackBarType.success,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Shorthand to display an error SnackBar (Coral warning badge).
  static void showError(
    BuildContext context,
    String message, {
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message,
      type: SnackBarType.error,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Shorthand to display an informational SnackBar (Ice blue info badge).
  static void showInfo(
    BuildContext context,
    String message, {
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message,
      type: SnackBarType.info,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}
