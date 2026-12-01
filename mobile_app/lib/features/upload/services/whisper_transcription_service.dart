import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'audio_converter_service.dart';
import 'whisper_ffi_binding.dart';

abstract class IWhisperTranscriptionService {
  Future<String> getModelPath();
  Future<bool> isModelDownloaded();
  Future<void> downloadModel({
    void Function(int received, int total)? onProgress,
  });
  Future<File> transcribeAudioToFile(
    String audioPath, {
    String language = 'auto',
  });
}

class WhisperTranscriptionService implements IWhisperTranscriptionService {
  static const String modelUrl =
      'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin';
  static const String modelFileName = 'ggml-base.bin';

  final Dio _dio;
  final IWhisperFfiBinding _ffiBinding;
  final IAudioConverterService _audioConverter;
  final Future<Directory> Function() _docsDirProvider;
  final Future<Directory> Function() _tempDirProvider;

  WhisperTranscriptionService({
    Dio? dio,
    IWhisperFfiBinding? ffiBinding,
    IAudioConverterService? audioConverter,
    Future<Directory> Function()? docsDirProvider,
    Future<Directory> Function()? tempDirProvider,
  })  : _dio = dio ?? Dio(),
        _ffiBinding = ffiBinding ?? WhisperFfiBinding(),
        _audioConverter = audioConverter ?? AudioConverterService(),
        _docsDirProvider = docsDirProvider ?? getApplicationDocumentsDirectory,
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  @override
  Future<String> getModelPath() async {
    final docsDir = await _docsDirProvider();
    final modelDir = Directory('${docsDir.path}/whisper_models');
    if (!modelDir.existsSync()) {
      await modelDir.create(recursive: true);
    }
    return '${modelDir.path}/$modelFileName';
  }

  @override
  Future<bool> isModelDownloaded() async {
    final path = await getModelPath();
    final file = File(path);
    if (!file.existsSync()) return false;
    // Check non-empty
    return file.lengthSync() > 1024 * 1024; // Base model is ~148MB
  }

  @override
  Future<void> downloadModel({
    void Function(int received, int total)? onProgress,
  }) async {
    final targetPath = await getModelPath();
    final tempPath = '$targetPath.part';

    try {
      await _dio.download(
        modelUrl,
        tempPath,
        onReceiveProgress: onProgress,
      );

      final tempFile = File(tempPath);
      if (tempFile.existsSync()) {
        await tempFile.rename(targetPath);
      }
    } catch (e) {
      final tempFile = File(tempPath);
      if (tempFile.existsSync()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<File> transcribeAudioToFile(
    String audioPath, {
    String language = 'auto',
  }) async {
    // 1. Ensure model exists
    final isDownloaded = await isModelDownloaded();
    if (!isDownloaded) {
      await downloadModel();
    }

    final modelPath = await getModelPath();

    // 2. Prepare 16 kHz PCM WAV input (leaves original audio untouched)
    final wavPath = await _audioConverter.convertToWav16k(audioPath);

    // 3. Prepare output .txt file path in application temp cache
    final tempDir = await _tempDirProvider();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final audioName = audioPath.split(Platform.pathSeparator).last.split('.').first;
    final outTxtPath = '${tempDir.path}/transcript_${audioName}_$timestamp.txt';

    try {
      // 4. Run native C++ inference via FFI
      final statusCode = await _ffiBinding.transcribe(
        modelPath: modelPath,
        wavPath: wavPath,
        outputTxtPath: outTxtPath,
        language: language,
      );

      if (statusCode != 0) {
        throw Exception(
            'Whisper native transcription failed with exit code $statusCode');
      }
    } finally {
      if (wavPath != audioPath) {
        final tempWav = File(wavPath);
        if (tempWav.existsSync()) {
          try {
            await tempWav.delete();
          } catch (_) {}
        }
      }
    }

    final txtFile = File(outTxtPath);
    if (!txtFile.existsSync()) {
      // Ensure file exists even if engine wrote nothing
      await txtFile.writeAsString('[No speech detected in audio file]');
    }

    return txtFile;
  }
}
