import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/omni_doc_app_bar.dart';

class DashboardTopBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback? onProfileTap;
  final VoidCallback? onOptionsTap;

  const DashboardTopBar({
    super.key,
    this.onProfileTap,
    this.onOptionsTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return OmniDocAppBar(
      titleText: 'OmniDoc AI',
      actions: [
        Center(
          child: InkWell(
            onTap: onProfileTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.outlineVariant,
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                'ED',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Center(
          child: InkWell(
            onTap: onOptionsTap,
            borderRadius: BorderRadius.circular(8),
            child: const SizedBox(
              width: 32,
              height: 32,
              child: Icon(
                Icons.more_vert,
                color: AppColors.onSurfaceVariant,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}
