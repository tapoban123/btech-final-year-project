import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/utils/app_snackbar.dart';

void main() {
  group('AppSnackBar Widget Tests', () {
    Widget createTestApp({required Widget child}) {
      return MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: child,
            ),
          ),
        ),
      );
    }

    testWidgets('AppSnackBar.show displays message and default info icon',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppSnackBar.show(context, 'Custom info notification'),
              child: const Text('Show Info'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Info'));
      await tester.pump(); // Start animation
      await tester.pump(const Duration(milliseconds: 750)); // Finish slide animation

      expect(find.text('Custom info notification'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });

    testWidgets('AppSnackBar.showSuccess displays success icon and custom message',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppSnackBar.showSuccess(
                context,
                'Document deleted successfully',
              ),
              child: const Text('Show Success'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Success'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));

      expect(find.text('Document deleted successfully'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('AppSnackBar.showError displays error icon and custom message',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppSnackBar.showError(
                context,
                'Failed to delete 2 files',
              ),
              child: const Text('Show Error'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Error'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));

      expect(find.text('Failed to delete 2 files'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });

    testWidgets('AppSnackBar renders action button and triggers callback',
        (tester) async {
      var actionFired = false;

      await tester.pumpWidget(
        createTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppSnackBar.show(
                context,
                'File archived',
                actionLabel: 'UNDO',
                onAction: () {
                  actionFired = true;
                },
              ),
              child: const Text('Show Action'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Action'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));

      expect(find.text('File archived'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);

      await tester.tap(find.text('UNDO'));
      await tester.pump();

      expect(actionFired, isTrue);
    });

    testWidgets('AppSnackBar replaces existing SnackBar when called consecutively',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () => AppSnackBar.showSuccess(context, 'First message'),
                  child: const Text('First'),
                ),
                ElevatedButton(
                  onPressed: () => AppSnackBar.showError(context, 'Second message'),
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('First'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.text('First message'), findsOneWidget);

      await tester.tap(find.text('Second'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));

      expect(find.text('First message'), findsNothing);
      expect(find.text('Second message'), findsOneWidget);
    });
  });
}
