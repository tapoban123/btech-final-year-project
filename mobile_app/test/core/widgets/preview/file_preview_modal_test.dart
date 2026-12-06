import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/services/document_cache_service.dart';
import 'package:mobile_app/core/widgets/preview/audio_previewer.dart';
import 'package:mobile_app/core/widgets/preview/file_preview_screen.dart';
import 'package:mobile_app/core/widgets/preview/image_previewer.dart';
import 'package:mobile_app/core/widgets/preview/pdf_previewer.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';

class MockAudioPlayer extends Mock implements AudioPlayer {}
class MockDocumentCacheService extends Mock implements DocumentCacheService {}

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(DeviceFileSource(''));
  });

  late MockAudioPlayer mockPlayer;
  late StreamController<PlayerState> stateCtrl;
  late StreamController<Duration> posCtrl;
  late StreamController<Duration> durCtrl;
  late StreamController<void> compCtrl;

  setUp(() {
    mockPlayer = MockAudioPlayer();
    stateCtrl = StreamController<PlayerState>.broadcast();
    posCtrl = StreamController<Duration>.broadcast();
    durCtrl = StreamController<Duration>.broadcast();
    compCtrl = StreamController<void>.broadcast();

    when(() => mockPlayer.onPlayerStateChanged).thenAnswer((_) => stateCtrl.stream);
    when(() => mockPlayer.onPositionChanged).thenAnswer((_) => posCtrl.stream);
    when(() => mockPlayer.onDurationChanged).thenAnswer((_) => durCtrl.stream);
    when(() => mockPlayer.onPlayerComplete).thenAnswer((_) => compCtrl.stream);
    when(() => mockPlayer.dispose()).thenAnswer((_) async {});
  });

  tearDown(() {
    stateCtrl.close();
    posCtrl.close();
    durCtrl.close();
    compCtrl.close();
  });

  group('FilePreviewScreen Widget Tests', () {
    testWidgets('renders ImagePreviewer for DocumentType.image', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FilePreviewScreen(
            title: 'Screenshot.png',
            type: DocumentType.image,
          ),
        ),
      );

      expect(find.text('Screenshot.png'), findsAtLeastNWidgets(1));
      expect(find.byType(ImagePreviewer), findsOneWidget);
      expect(find.byKey(const Key('close_preview_modal_button')), findsOneWidget);
    });

    testWidgets('renders AudioPreviewer for DocumentType.audio', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'VoiceMemo.m4a',
            type: DocumentType.audio,
            player: mockPlayer,
          ),
        ),
      );

      expect(find.text('VoiceMemo.m4a'), findsAtLeastNWidgets(1));
      expect(find.byType(AudioPreviewer), findsOneWidget);
    });

    testWidgets('renders PdfPreviewer for DocumentType.pdf', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FilePreviewScreen(
            title: 'Contract.pdf',
            type: DocumentType.pdf,
          ),
        ),
      );

      expect(find.text('Contract.pdf'), findsAtLeastNWidgets(1));
      expect(find.byType(PdfPreviewer), findsOneWidget);
    });

    testWidgets('FilePreviewScreen.push navigates to preview screen and back button pops it',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    FilePreviewScreen.push(
                      context,
                      title: 'Sample.png',
                      type: DocumentType.image,
                    );
                  },
                  child: const Text('Open Screen'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Screen'));
      await tester.pumpAndSettle();

      expect(find.text('Sample.png'), findsAtLeastNWidgets(1));
      expect(find.byType(FilePreviewScreen), findsOneWidget);

      // Tap back button
      await tester.tap(find.byKey(const Key('close_preview_modal_button')));
      await tester.pumpAndSettle();

      expect(find.byType(FilePreviewScreen), findsNothing);
    });

    testWidgets('shows enlarged loading spinner during first fetch for remote URL',
        (tester) async {
      final mockCache = MockDocumentCacheService();
      final downloadCompleter = Completer<String>();

      when(() => mockCache.getCachedFilePath(any(),
              filename: any(named: 'filename')))
          .thenAnswer((_) async => null);
      when(() => mockCache.downloadAndCache(
            any(),
            filename: any(named: 'filename'),
            onProgress: any(named: 'onProgress'),
          )).thenAnswer((_) => downloadCompleter.future);

      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'Remote_Doc.pdf',
            type: DocumentType.pdf,
            url: 'https://cloudinary.com/remote.pdf',
            cacheService: mockCache,
          ),
        ),
      );

      // Pump microtasks to enter loading state
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Complete download
      downloadCompleter.complete('/path/to/downloaded.pdf');
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(PdfPreviewer), findsOneWidget);
    });

    testWidgets('tracks and displays clean download progress percentage inside ring',
        (tester) async {
      final mockCache = MockDocumentCacheService();
      DownloadProgressCallback? capturedCallback;

      when(() => mockCache.getCachedFilePath(any(),
              filename: any(named: 'filename')))
          .thenAnswer((_) async => null);
      when(() => mockCache.downloadAndCache(
            any(),
            filename: any(named: 'filename'),
            onProgress: any(named: 'onProgress'),
          )).thenAnswer((inv) {
        capturedCallback = inv.namedArguments[const Symbol('onProgress')]
            as DownloadProgressCallback?;
        return Completer<String>().future;
      });

      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'BigReport.pdf',
            type: DocumentType.pdf,
            url: 'https://cloudinary.com/big.pdf',
            cacheService: mockCache,
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Simulate 50% download progress
      capturedCallback?.call(0.5, 512 * 1024, 1024 * 1024);
      await tester.pump();

      // Only clean percentage is rendered, no verbose downloading sentences
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Downloading document...'), findsNothing);
      expect(find.text('Fetching document from network'), findsNothing);
    });

    testWidgets('loads immediately from cache without spinner if already cached',
        (tester) async {
      final mockCache = MockDocumentCacheService();

      when(() => mockCache.getCachedFilePath(any(),
              filename: any(named: 'filename')))
          .thenAnswer((_) async => '/cached/path/doc.pdf');

      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'Already_Cached.pdf',
            type: DocumentType.pdf,
            url: 'https://cloudinary.com/cached.pdf',
            cacheService: mockCache,
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(PdfPreviewer), findsOneWidget);
      verifyNever(() => mockCache.downloadAndCache(any(),
          filename: any(named: 'filename'),
          onProgress: any(named: 'onProgress')));
    });

    testWidgets('passes initialPage through to PdfPreviewer', (tester) async {
      final mockCache = MockDocumentCacheService();

      when(() => mockCache.getCachedFilePath(any(),
              filename: any(named: 'filename')))
          .thenAnswer((_) async => '/cached/path/manual.pdf');

      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'Manual.pdf',
            type: DocumentType.pdf,
            url: 'https://cloudinary.com/manual.pdf',
            initialPage: 14,
            cacheService: mockCache,
          ),
        ),
      );

      await tester.pump();

      final pdfPreviewer =
          tester.widget<PdfPreviewer>(find.byType(PdfPreviewer));
      expect(pdfPreviewer.initialPage, 14);
    });

    testWidgets('shows error and retry button if remote download fails',
        (tester) async {
      final mockCache = MockDocumentCacheService();

      when(() => mockCache.getCachedFilePath(any(),
              filename: any(named: 'filename')))
          .thenAnswer((_) async => null);
      when(() => mockCache.downloadAndCache(
            any(),
            filename: any(named: 'filename'),
            onProgress: any(named: 'onProgress'),
          )).thenThrow(Exception('Network error'));

      await tester.pumpWidget(
        MaterialApp(
          home: FilePreviewScreen(
            title: 'Error_Doc.pdf',
            type: DocumentType.pdf,
            url: 'https://cloudinary.com/error.pdf',
            cacheService: mockCache,
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Failed to load document preview'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
