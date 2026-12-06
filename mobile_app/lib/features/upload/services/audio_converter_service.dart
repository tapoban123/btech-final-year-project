import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

abstract class IAudioConverterService {
  /// Converts [inputPath] to a 16 kHz PCM WAV file compatible with Whisper.
  /// Returns [inputPath] directly if it is already a 16 kHz 16-bit PCM WAV.
  Future<String> convertToWav16k(String inputPath);
}

class AudioConverterService implements IAudioConverterService {
  static const MethodChannel _defaultChannel =
      MethodChannel('com.tapobanray.omnidocai/audio_converter');

  final MethodChannel _channel;
  final Future<Directory> Function() _tempDirProvider;

  AudioConverterService({
    MethodChannel? channel,
    Future<Directory> Function()? tempDirProvider,
  })  : _channel = channel ?? _defaultChannel,
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  @override
  Future<String> convertToWav16k(String inputPath) async {
    final sourceFile = File(inputPath);
    if (!sourceFile.existsSync()) {
      throw ArgumentError('Audio file does not exist at $inputPath');
    }

    if (inputPath.toLowerCase().endsWith('.wav') &&
        _isAlready16kPcmWav(sourceFile)) {
      return inputPath;
    }

    final tempDir = await _tempDirProvider();
    final outputPath =
        '${tempDir.path}${Platform.pathSeparator}whisper_16k_${DateTime.now().microsecondsSinceEpoch}.wav';

    final convertedPath = await _channel.invokeMethod<String>(
      'convertToWav16k',
      <String, dynamic>{
        'inputPath': inputPath,
        'outputPath': outputPath,
      },
    );

    if (convertedPath == null || convertedPath.isEmpty) {
      throw PlatformException(
        code: 'CONVERSION_EMPTY',
        message: 'Native audio converter returned an empty file path.',
      );
    }

    return convertedPath;
  }

  /// Inspects RIFF/WAVE chunks to check if the file is already 16 kHz, 16-bit
  /// mono or stereo PCM WAV with non-empty audio data.
  bool _isAlready16kPcmWav(File file) {
    RandomAccessFile? raf;
    try {
      final length = file.lengthSync();
      if (length < 44) return false;

      raf = file.openSync(mode: FileMode.read);
      final header = raf.readSync(12);
      if (header.length < 12) return false;

      final riff = String.fromCharCodes(header.sublist(0, 4));
      final wave = String.fromCharCodes(header.sublist(8, 12));
      if (riff != 'RIFF' || wave != 'WAVE') return false;

      int? audioFormat;
      int? channels;
      int? sampleRate;
      int? bitsPerSample;
      int dataSize = 0;

      int offset = 12;
      while (offset + 8 <= length) {
        raf.setPositionSync(offset);
        final chunkHeader = raf.readSync(8);
        if (chunkHeader.length < 8) break;

        final chunkId = String.fromCharCodes(chunkHeader.sublist(0, 4));
        final chunkData = ByteData.sublistView(chunkHeader);
        final chunkSize = chunkData.getUint32(4, Endian.little);

        if (chunkId == 'fmt ' && chunkSize >= 16 && offset + 8 + 16 <= length) {
          final fmtBytes = raf.readSync(16);
          final fmtData = ByteData.sublistView(fmtBytes);
          audioFormat = fmtData.getUint16(0, Endian.little);
          channels = fmtData.getUint16(2, Endian.little);
          sampleRate = fmtData.getUint32(4, Endian.little);
          bitsPerSample = fmtData.getUint16(14, Endian.little);
        } else if (chunkId == 'data') {
          dataSize = chunkSize;
        }

        if (audioFormat != null && dataSize > 0) {
          break;
        }

        // RIFF chunks are word-aligned (padded to even byte boundary)
        final paddedSize = chunkSize + (chunkSize.isOdd ? 1 : 0);
        if (paddedSize <= 0 && chunkSize != 0) break;
        offset += 8 + paddedSize;
      }

      return audioFormat == 1 &&
          (channels == 1 || channels == 2) &&
          sampleRate == 16000 &&
          bitsPerSample == 16 &&
          dataSize > 0;
    } catch (_) {
      return false;
    } finally {
      raf?.closeSync();
    }
  }
}
