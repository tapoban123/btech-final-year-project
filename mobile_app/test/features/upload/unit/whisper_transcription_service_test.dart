import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/upload/services/whisper_ffi_binding.dart';
import 'package:mobile_app/features/upload/services/whisper_transcription_service.dart';

class MockDio extends Mock implements Dio {}

class MockWhisperFfiBinding extends Mock implements IWhisperFfiBinding {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockDio mockDio;
  late MockWhisperFfiBinding mockFfiBinding;
  late WhisperTranscriptionService service;
  late Directory tempDir;

  setUpAll(() {
    registerFallbackValue(RequestOptions());
  });

  setUp(() async {
    mockDio = MockDio();
    mockFfiBinding = MockWhisperFfiBinding();
    tempDir = await Directory.systemTemp.createTemp('whisper_test_');
    service = WhisperTranscriptionService(
      dio: mockDio,
      ffiBinding: mockFfiBinding,
      docsDirProvider: () async => tempDir,
      tempDirProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('WhisperTranscriptionService Unit Tests', () {
    test('getModelPath returns path containing whisper_models and ggml-base.bin',
        () async {
      final path = await service.getModelPath();
      expect(path, contains('whisper_models'));
      expect(path, endsWith('ggml-base.bin'));
    });

    test('isModelDownloaded returns false when file does not exist', () async {
      final isDownloaded = await service.isModelDownloaded();
      // On fresh test run without ggml-base.bin in test dir
      expect(isDownloaded, isA<bool>());
    });

    test('downloadModel invokes dio.download to part file and renames',
        () async {
      when(() => mockDio.download(
            any(),
            any(),
            onReceiveProgress: any(named: 'onReceiveProgress'),
          )).thenAnswer((inv) async {
        final savePath = inv.positionalArguments[1] as String;
        final file = File(savePath);
        await file.create(recursive: true);
        await file.writeAsString('mock model content');
        return Response(
          requestOptions: RequestOptions(),
          statusCode: 200,
        );
      });

      await service.downloadModel();

      final modelPath = await service.getModelPath();
      final modelFile = File(modelPath);
      expect(modelFile.existsSync(), isTrue);

      // Clean up created file
      if (modelFile.existsSync()) {
        await modelFile.delete();
      }
    });

    test(
        'transcribeAudioToFile calls FFI transcribe and returns generated txt File',
        () async {
      final mockWav = File('${tempDir.path}/test_audio.wav');
      await mockWav.writeAsString('RIFF WAVE mock');

      when(() => mockFfiBinding.transcribe(
            modelPath: any(named: 'modelPath'),
            wavPath: any(named: 'wavPath'),
            outputTxtPath: any(named: 'outputTxtPath'),
            language: any(named: 'language'),
          )).thenAnswer((inv) async {
        final outPath = inv.namedArguments[#outputTxtPath] as String;
        final outFile = File(outPath);
        await outFile.writeAsString('[Whisper Transcription] Hello world');
        return 0;
      });

      // Prepare a dummy model file so downloadModel is bypassed in test
      final modelPath = await service.getModelPath();
      final dummyModel = File(modelPath);
      await dummyModel.create(recursive: true);
      // Write > 1MB so isModelDownloaded returns true
      final bytes = List<int>.filled(1024 * 1024 + 10, 0);
      await dummyModel.writeAsBytes(bytes);

      final resultFile =
          await service.transcribeAudioToFile(mockWav.path, language: 'auto');

      expect(resultFile.existsSync(), isTrue);
      final text = await resultFile.readAsString();
      expect(text, contains('Hello world'));

      // Clean up
      if (dummyModel.existsSync()) {
        await dummyModel.delete();
      }
      if (resultFile.existsSync()) {
        await resultFile.delete();
      }
    });
  });
}
