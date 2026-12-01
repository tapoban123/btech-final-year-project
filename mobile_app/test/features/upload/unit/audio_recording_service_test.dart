import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/upload/services/audio_recording_service.dart';
import 'package:record/record.dart';

class MockAudioRecorder extends Mock implements AudioRecorder {}

void main() {
  late MockAudioRecorder mockRecorder;
  late AudioRecordingService service;

  setUpAll(() {
    registerFallbackValue(const RecordConfig());
  });

  setUp(() {
    mockRecorder = MockAudioRecorder();
    service = AudioRecordingService(recorder: mockRecorder);
  });

  group('AudioRecordingService Unit Tests', () {
    test('start records 16 kHz mono WAV with headers so Android and iOS produce valid WAV files',
        () async {
      RecordConfig? capturedConfig;
      when(() => mockRecorder.start(any(), path: any(named: 'path')))
          .thenAnswer((inv) async {
        capturedConfig = inv.positionalArguments.first as RecordConfig;
      });

      await service.start(path: '/tmp/voice_test.wav');

      expect(capturedConfig, isNotNull);
      expect(capturedConfig!.encoder, AudioEncoder.wav);
      expect(capturedConfig!.sampleRate, 16000);
      expect(capturedConfig!.numChannels, 1);
    });
  });
}
