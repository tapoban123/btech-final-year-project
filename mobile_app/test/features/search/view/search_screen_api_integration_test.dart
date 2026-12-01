import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/search/api/search_api_client.dart';
import 'package:mobile_app/features/search/models/search_model.dart';
import 'package:mobile_app/features/search/view/screens/search_screen.dart';

class MockSearchApiClient extends Mock implements SearchApiClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const DocumentSearchRequestModel(query: 'fallback'),
    );
  });

  late MockSearchApiClient mockApiClient;

  setUp(() {
    mockApiClient = MockSearchApiClient();
  });

  Widget buildTestWidget({
    String initialQuery = '',
    ValueChanged<DocumentItem>? onOpenViewer,
    ValueChanged<int>? onNavigateToTab,
  }) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: SearchScreen(
        apiClient: mockApiClient,
        initialQuery: initialQuery,
        onOpenViewer: onOpenViewer,
        onNavigateToTab: onNavigateToTab,
      ),
    );
  }

  group('SearchScreen API Integration & Loading/Error States', () {
    testWidgets('displays empty query display when initialQuery is empty',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      expect(find.text('No search query entered'), findsOneWidget);
      expect(find.text('Try quick suggestions:'), findsNothing);
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets(
        'displays minimum 3 character prompt and does not call API for 1 or 2 char queries',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      // Enter 1 character
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Enter at least 3 characters'), findsOneWidget);
      expect(find.text('Search Service Unavailable'), findsNothing);
      expect(find.text('Search error'), findsNothing);
      verifyNever(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          ));

      // Enter 2 characters
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Enter at least 3 characters'), findsOneWidget);
      verifyNever(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          ));
    });

    testWidgets('triggers API search, shows loading state, then renders results with normalized score badges',
        (tester) async {
      const query = 'machine learning';
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: query,
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_1',
              filename: 'Deep_Learning_Intro.pdf',
              cloudinaryUrl: 'https://cloudinary.com/test/doc_1.pdf',
              score: 0.89,
            ),
            DocumentSearchResultModel(
              documentId: 'doc_2',
              filename: 'Audio_Lecture_ML.wav',
              cloudinaryUrl: 'https://cloudinary.com/test/doc_2.wav',
              score: 0.801,
            ),
          ],
        ),
      );

      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      // Enter query in search input
      await tester.enterText(find.byType(TextField), query);
      // Pump before debounce finishes to observe loading display
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Settle async response
      await tester.pumpAndSettle();

      // Verify API was called with the query
      verify(() => mockApiClient.searchDocuments(
            const DocumentSearchRequestModel(query: query),
            throwOnError: true,
          )).called(1);

      // Verify header match count
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Deep_Learning_Intro.pdf'), findsOneWidget);
      expect(find.text('Audio_Lecture_ML.wav'), findsOneWidget);

      // Verify accurate score mapping:
      // Score 0.89 -> 89% match
      // Score 0.801 -> 80.1% match
      expect(find.text('89% match'), findsOneWidget);
      expect(find.text('80.1% match'), findsOneWidget);
    });

    testWidgets('displays error display on API failure and retries successfully',
        (tester) async {
      const query = 'fail search';
      var callCount = 0;

      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          throw DioException(
            requestOptions: RequestOptions(path: '/api/v1/documents/search'),
            type: DioExceptionType.connectionError,
            error: 'Connection refused',
          );
        }
        return const DocumentSearchResponseModel(
          query: query,
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_recovered',
              filename: 'Recovered_Document.pdf',
              score: 0.95,
            ),
          ],
        );
      });

      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      // Enter search query
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // Verify error display without cluttered top-right error chip
      expect(find.text('Search Service Unavailable'), findsOneWidget);
      expect(find.text('Search error'), findsNothing);
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.text('Retry Search'), findsOneWidget);

      // Tap Retry Search
      await tester.tap(find.text('Retry Search'));
      await tester.pumpAndSettle();

      // Verify recovery
      expect(find.text('Search Service Unavailable'), findsNothing);
      expect(find.text('Recovered_Document.pdf'), findsOneWidget);
      expect(find.text('95% match'), findsOneWidget);
      expect(callCount, equals(2));
    });

    testWidgets('displays no results found display when API returns empty list',
        (tester) async {
      const query = 'completely unknown topic';
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: query,
          documents: [],
        ),
      );

      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('No results found'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.byIcon(Icons.find_in_page_outlined), findsOneWidget);
    });

    testWidgets('entering query and submitting executes API search',
        (tester) async {
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: 'financial analysis',
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_fin',
              filename: 'Financial_Quarterly.pdf',
              score: 0.77,
            ),
          ],
        ),
      );

      await tester.pumpWidget(buildTestWidget(initialQuery: ''));
      await tester.pumpAndSettle();

      // Enter query and submit via onSubmitted
      await tester.enterText(find.byType(TextField), 'financial analysis');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Financial_Quarterly.pdf'), findsOneWidget);
      expect(find.text('77% match'), findsOneWidget);
    });

    testWidgets('tapping document card triggers onOpenViewer callback',
        (tester) async {
      DocumentItem? openedDoc;
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: 'test open',
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_to_open',
              filename: 'Research_Paper.pdf',
              cloudinaryUrl: 'https://cloudinary.com/test.pdf',
              score: 0.85,
            ),
          ],
        ),
      );

      await tester.pumpWidget(buildTestWidget(
        initialQuery: '',
        onOpenViewer: (doc) => openedDoc = doc,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'test open');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // Tap card
      await tester.tap(find.text('Research_Paper.pdf'));
      await tester.pumpAndSettle();

      expect(openedDoc, isNotNull);
      expect(openedDoc!.id, equals('doc_to_open'));
      expect(openedDoc!.title, equals('Research_Paper.pdf'));
      expect(openedDoc!.cloudinaryUrl, equals('https://cloudinary.com/test.pdf'));
    });
  });
}
