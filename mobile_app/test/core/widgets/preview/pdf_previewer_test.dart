import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/widgets/preview/pdf_previewer.dart';

void main() {
  group('PdfPreviewer Widget Tests', () {
    testWidgets('renders fallback when filePath is null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PdfPreviewer(
              filePath: null,
              title: 'Doc.pdf',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Doc.pdf'), findsOneWidget);
      expect(find.text('PDF file path not found'), findsOneWidget);
      expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
    });

    testWidgets('renders fallback when file does not exist', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PdfPreviewer(
              filePath: '/invalid/file/path.pdf',
              title: 'Quarterly_Report.pdf',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Quarterly_Report.pdf'), findsOneWidget);
      expect(find.text('PDF file path not found'), findsOneWidget);
    });

    testWidgets('updates when filePath changes via didUpdateWidget',
        (tester) async {
      String? currentPath;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    PdfPreviewer(
                      filePath: currentPath,
                      title: 'DynamicDoc.pdf',
                    ),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          currentPath = '/still/invalid/new_path.pdf';
                        });
                      },
                      child: const Text('Change Path'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      await tester.pump();

      expect(find.text('PDF file path not found'), findsOneWidget);

      // Trigger didUpdateWidget by updating the path
      await tester.tap(find.text('Change Path'));
      await tester.pump();

      // State was reset and re-evaluated properly
      expect(find.text('DynamicDoc.pdf'), findsOneWidget);
      expect(find.text('PDF file path not found'), findsOneWidget);
    });

    testWidgets('exposes configurable initialPage defaulting to 1',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PdfPreviewer(
                  filePath: null,
                  title: 'DefaultPage.pdf',
                ),
                PdfPreviewer(
                  filePath: null,
                  title: 'JumpPage.pdf',
                  initialPage: 7,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final previewers = tester
          .widgetList<PdfPreviewer>(find.byType(PdfPreviewer))
          .toList();
      expect(previewers[0].initialPage, 1);
      expect(previewers[1].initialPage, 7);
    });
  });
}
