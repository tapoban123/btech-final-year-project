import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/upload/services/audio_converter_service.dart';

Uint8List _buildMinimalPcmWav({
  required int sampleRate,
  required int channels,
  int bitsPerSample = 16,
  int dataBytes = 32,
}) {
  final byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
  final blockAlign = channels * (bitsPerSample ~/ 8);
  final buffer = ByteData(44 + dataBytes);

  // RIFF header
  buffer.setUint8(0, 0x52); // R
  buffer.setUint8(1, 0x49); // I
  buffer.setUint8(2, 0x46); // F
  buffer.setUint8(3, 0x46); // F
  buffer.setUint32(4, 36 + dataBytes, Endian.little);
  buffer.setUint8(8, 0x57); // W
  buffer.setUint8(9, 0x41); // A
  buffer.setUint8(10, 0x56); // V
  buffer.setUint8(11, 0x45); // E

  // fmt chunk
  buffer.setUint8(12, 0x66); // f
  buffer.setUint8(13, 0x6D); // m
  buffer.setUint8(14, 0x74); // t
  buffer.setUint8(15, 0x20); // ' '
  buffer.setUint32(16, 16, Endian.little);
  buffer.setUint16(20, 1, Endian.little); // PCM
  buffer.setUint16(22, channels, Endian.little);
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, byteRate, Endian.little);
  buffer.setUint16(32, blockAlign, Endian.little);
  buffer.setUint16(34, bitsPerSample, Endian.little);

  // data chunk
  buffer.setUint8(36, 0x64); // d
  buffer.setUint8(37, 0x61); // a
  buffer.setUint8(38, 0x74); // t
  buffer.setUint8(39, 0x61); // a
  buffer.setUint32(40, dataBytes, Endian.little);

  return buffer.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'com.tapobanray.omnidocai/audio_converter_test';
  const channel = MethodChannel(channelName);

  late Directory tempDir;
  late AudioConverterService converter;
  final recordedCalls = <MethodCall>[];

  setUp(() async {
    recordedCalls.clear();
    tempDir = await Directory.systemTemp.createTemp('audio_conv_test_');
    converter = AudioConverterService(
      channel: channel,
      tempDirProvider: () async => tempDir,
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      recordedCalls.add(call);
      if (call.method == 'convertToWav16k') {
        final args = call.arguments as Map<Object?, Object?>;
        final outPath = args['outputPath'] as String;
        await File(outPath).writeAsBytes(_buildMinimalPcmWav(
          sampleRate: 16000,
          channels: 1,
        ));
        return outPath;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('AudioConverterService Unit Tests', () {
    test('returns 16 kHz PCM WAV directly without invoking native channel',
        () async {
      final wav16k = File('${tempDir.path}/voice_16k.wav');
      await wav16k.writeAsBytes(_buildMinimalPcmWav(
        sampleRate: 16000,
        channels: 1,
      ));

      final resultPath = await converter.convertToWav16k(wav16k.path);

      expect(resultPath, equals(wav16k.path));
      expect(recordedCalls, isEmpty);
    });

    test('invokes native MethodChannel for 44.1 kHz WAV files like harvard.wav',
        () async {
      final wav44k = File('${tempDir.path}/harvard.wav');
      await wav44k.writeAsBytes(_buildMinimalPcmWav(
        sampleRate: 44100,
        channels: 2,
      ));

      final resultPath = await converter.convertToWav16k(wav44k.path);

      expect(recordedCalls.length, 1);
      expect(recordedCalls.first.method, 'convertToWav16k');
      final args = recordedCalls.first.arguments as Map<Object?, Object?>;
      expect(args['inputPath'], wav44k.path);
      expect(resultPath, endsWith('.wav'));
      expect(resultPath, isNot(equals(wav44k.path)));
      expect(File(resultPath).existsSync(), isTrue);
    });

    test('invokes native MethodChannel for compressed formats (.mp3, .m4a)',
        () async {
      final mp3File = File('${tempDir.path}/meeting.mp3');
      await mp3File.writeAsBytes(const [0x49, 0x44, 0x33, 0x03]); // ID3 stub

      final resultPath = await converter.convertToWav16k(mp3File.path);

      expect(recordedCalls.length, 1);
      expect(recordedCalls.first.method, 'convertToWav16k');
      expect(File(resultPath).existsSync(), isTrue);
    });

    test('throws ArgumentError when input file does not exist', () async {
      expect(
        () => converter.convertToWav16k('${tempDir.path}/missing.wav'),
        throwsArgumentError,
      );
    });
  });
}
