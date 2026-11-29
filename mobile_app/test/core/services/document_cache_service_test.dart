import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/services/document_cache_service.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late Directory tempTestDir;
  late DocumentCacheService cacheService;

  setUp(() async {
    mockDio = MockDio();
    tempTestDir = await Directory.systemTemp.createTemp('doc_cache_test_');
    cacheService = DocumentCacheService(
      dio: mockDio,
      directoryProvider: () async => tempTestDir,
    );
  });

  tearDown(() async {
    if (tempTestDir.existsSync()) {
      tempTestDir.deleteSync(recursive: true);
    }
  });

  group('DocumentCacheService Tests', () {
    test('returns null when URL is empty or file not cached', () async {
      expect(await cacheService.getCachedFilePath(''), isNull);
      expect(
        await cacheService.getCachedFilePath(
          'https://example.com/missing.pdf',
          filename: 'missing.pdf',
        ),
        isNull,
      );
    });

    test('returns local path if filePath already exists on disk', () async {
      final sampleFile = File('${tempTestDir.path}/sample.pdf');
      sampleFile.writeAsStringSync('content');

      final cached = await cacheService.getCachedFilePath(sampleFile.path);
      expect(cached, sampleFile.path);
    });

    test('downloads and caches remote file on first fetch', () async {
      const url = 'https://res.cloudinary.com/demo/test_doc.pdf';

      when(() => mockDio.download(
            url,
            any(),
            onReceiveProgress: any(named: 'onReceiveProgress'),
          )).thenAnswer((invocation) async {
        final destPath = invocation.positionalArguments[1] as String;
        final file = File(destPath);
        file.writeAsStringSync('dummy pdf payload');
        return Response(
          requestOptions: RequestOptions(path: url),
          statusCode: 200,
        );
      });

      final cachedPath = await cacheService.downloadAndCache(
        url,
        filename: 'test_doc.pdf',
      );

      expect(File(cachedPath).existsSync(), isTrue);
      expect(File(cachedPath).readAsStringSync(), 'dummy pdf payload');
      verify(() => mockDio.download(url, any(),
          onReceiveProgress: any(named: 'onReceiveProgress'))).called(1);

      // On second fetch, should return from cache without downloading again
      final secondPath = await cacheService.downloadAndCache(
        url,
        filename: 'test_doc.pdf',
      );
      expect(secondPath, cachedPath);
      // Still only called once!
      verifyNever(() => mockDio.download(url, any(),
          onReceiveProgress: any(named: 'onReceiveProgress')));
    });

    test('calls onProgress callback with progress, received, and total bytes',
        () async {
      const url = 'https://res.cloudinary.com/demo/progress_doc.pdf';
      double capturedProgress = 0.0;
      int capturedReceived = 0;
      int capturedTotal = 0;

      when(() => mockDio.download(
            url,
            any(),
            onReceiveProgress: any(named: 'onReceiveProgress'),
          )).thenAnswer((invocation) async {
        final progressCb = invocation.namedArguments[const Symbol('onReceiveProgress')]
            as void Function(int, int)?;
        progressCb?.call(500, 1000);
        final destPath = invocation.positionalArguments[1] as String;
        final file = File(destPath);
        file.writeAsStringSync('pdf content');
        return Response(
          requestOptions: RequestOptions(path: url),
          statusCode: 200,
        );
      });

      await cacheService.downloadAndCache(
        url,
        filename: 'progress_doc.pdf',
        onProgress: (progress, received, total) {
          capturedProgress = progress;
          capturedReceived = received;
          capturedTotal = total;
        },
      );

      expect(capturedProgress, 0.5);
      expect(capturedReceived, 500);
      expect(capturedTotal, 1000);
    });

    test('getCachedFilePath finds cached file by URL hash prefix even if filename differs',
        () async {
      const url = 'https://res.cloudinary.com/demo/hash_lookup.pdf';
      final file = await cacheService.getTargetCacheFile(url, filename: 'original_name.pdf');
      file.writeAsStringSync('cached data');

      // Lookup with different or omitted filename
      final foundPath = await cacheService.getCachedFilePath(url);
      expect(foundPath, file.path);
    });

    test('throws ArgumentError on empty URL in downloadAndCache', () async {
      expect(
        () => cacheService.downloadAndCache(''),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('clearCache deletes the cache directory', () async {
      const url = 'https://example.com/image.png';
      final file = await cacheService.getTargetCacheFile(url, filename: 'image.png');
      file.writeAsStringSync('image bytes');

      expect(file.existsSync(), isTrue);
      await cacheService.clearCache();
      expect(file.existsSync(), isFalse);
    });
  });
}
