import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Centralized confirmation dialog for single and batch document deletions.
class DocumentDeletionDialog {
  DocumentDeletionDialog._();

  /// Displays a confirmation dialog before deleting files.
  ///
  /// Returns `true` if the user confirms deletion, and `false` if cancelled.
  static Future<bool> show(
    BuildContext context, {
    required int count,
    String? filename,
  }) async {
    final isSingle = count == 1;
    final title = isSingle ? 'Delete Document' : 'Delete Selected Files';
    final message = isSingle
        ? 'Are you sure you want to delete ${filename != null ? '"$filename"' : 'this file'}? This action cannot be undone.'
        : 'Are you sure you want to delete $count selected file(s)? This action cannot be undone.';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    return result ?? false;
  }
}
