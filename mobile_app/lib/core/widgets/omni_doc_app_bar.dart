import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Standardized AppBar across OmniDoc AI screens built directly on Flutter's [AppBar].
class OmniDocAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? titleText;
  final Widget? titleWidget;
  final IconData? leadingBadgeIcon;
  final VoidCallback? onBackTap;
  final Color backIconColor;
  final List<Widget>? actions;

  const OmniDocAppBar({
    super.key,
    this.titleText,
    this.titleWidget,
    this.leadingBadgeIcon,
    this.onBackTap,
    this.backIconColor = AppColors.primary,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    Widget? resolvedTitle = titleWidget;
    if (resolvedTitle == null && titleText != null) {
      resolvedTitle = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingBadgeIcon != null) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: Icon(
                leadingBadgeIcon,
                size: 17,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              titleText!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleMd.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.surfaceContainerLowest,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: kToolbarHeight,
      titleSpacing: onBackTap != null ? 0 : 16,
      shape: const Border(
        bottom: BorderSide(
          color: AppColors.outlineVariant,
          width: 1.0,
        ),
      ),
      leading: onBackTap != null
          ? IconButton(
              icon: Icon(
                Icons.arrow_back,
                color: backIconColor,
                size: 20,
              ),
              tooltip: 'Back',
              onPressed: onBackTap,
            )
          : null,
      title: resolvedTitle,
      actions: actions,
    );
  }
}
