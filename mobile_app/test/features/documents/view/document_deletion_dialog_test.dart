import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/documents/view/document_deletion_dialog.dart';

void main() {
  Widget buildTestWidget({
    required int count,
    String? filename,
    required void Function(bool? result) onResult,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              final res = await DocumentDeletionDialog.show(
                context,
                count: count,
                filename: filename,
              );
              onResult(res);
            },
            child: const Text('Open Dialog'),
          ),
        ),
      ),
    );
  }

  group('DocumentDeletionDialog Tests', () {
    testWidgets('renders single document title and filename correctly',
        (tester) async {
      bool? dialogResult;

      await tester.pumpWidget(buildTestWidget(
        count: 1,
        filename: 'Quarterly_Report.pdf',
        onResult: (res) => dialogResult = res,
      ));

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Document'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to delete "Quarterly_Report.pdf"? This action cannot be undone.',
        ),
        findsOneWidget,
      );

      // Tap Delete
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(dialogResult, isTrue);
    });

    testWidgets('renders batch count and message correctly', (tester) async {
      bool? dialogResult;

      await tester.pumpWidget(buildTestWidget(
        count: 3,
        onResult: (res) => dialogResult = res,
      ));

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Selected Files'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to delete 3 selected file(s)? This action cannot be undone.',
        ),
        findsOneWidget,
      );

      // Tap Cancel
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(dialogResult, isFalse);
    });
  });
}
