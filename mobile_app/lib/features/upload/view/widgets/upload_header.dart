import 'package:flutter/material.dart';
import '../../../../core/widgets/omni_doc_app_bar.dart';

class UploadHeader extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onBackTap;

  const UploadHeader({
    super.key,
    required this.onBackTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return OmniDocAppBar(
      titleText: 'Upload Documents',
      onBackTap: onBackTap,
    );
  }
}
