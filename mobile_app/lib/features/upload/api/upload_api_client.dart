import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/upload_response_model.dart';

/// API Client for file uploading and multimodal voice ingestion operations using global DioClient.
class UploadApiClient {
  final Dio _dio;
  final Duration networkDelay;

  UploadApiClient({
    Dio? dio,
    this.networkDelay = Duration.zero,
  }) : _dio = dio ?? DioClient().dio;

  Dio get client => _dio;

  Future<List<DocumentUploadResponseModel>> getRecentUploads() async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    return [];
  }

  /// Uploads a batch of files in a single multipart request to [ApiConstants.uploadDocuments].
  Future<List<DocumentUploadResponseModel>> uploadFiles(
    List<({String filename, String? filePath, String fileType})> files, {
    void Function(int sent, int total)? onSendProgress,
  }) async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }

    final validFiles = files
        .where((f) => f.filePath != null && f.filePath!.isNotEmpty)
        .toList();

    // If no valid file paths provided (e.g. offline mock or virtual files), return fallback processing models
    if (validFiles.isEmpty) {
      return files
          .map((f) => DocumentUploadResponseModel(
                id: 'up_${DateTime.now().millisecondsSinceEpoch}',
                filename: f.filename,
                contentType: f.fileType,
                status: 'processing',
                message: 'Processing file',
              ))
          .toList();
    }

    try {
      final multipartFiles = <MultipartFile>[];
      for (final f in validFiles) {
        multipartFiles.add(
          await MultipartFile.fromFile(
            f.filePath!,
            filename: f.filename,
          ),
        );
      }

      final formData = FormData.fromMap({
        'files': multipartFiles,
      });

      final response = await _dio.post(
        ApiConstants.uploadDocuments,
        data: formData,
        onSendProgress: onSendProgress,
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data != null) {
        final batch = DocumentBatchUploadResponseModel.fromJson(
          response.data as Map<String, dynamic>,
        );
        return batch.results;
      } else {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: 'Unexpected upload response status: ${response.statusCode}',
        );
      }
    } on DioException {
      rethrow;
    }
  }

  /// Uploads a single file to [ApiConstants.uploadDocuments].
  Future<DocumentUploadResponseModel> uploadFile(
    String filename,
    String fileType, {
    String? filePath,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final results = await uploadFiles([
      (filename: filename, filePath: filePath, fileType: fileType),
    ], onSendProgress: onSendProgress);
    if (results.isNotEmpty) {
      return results.first;
    }
    return DocumentUploadResponseModel(
      id: 'up_${DateTime.now().millisecondsSinceEpoch}',
      filename: filename,
      contentType: fileType,
      status: 'processing',
      message: 'Processing file',
    );
  }

  /// Uploads an audio file paired with its local `.txt` transcription to [ApiConstants.uploadAudioDocument].
  Future<DocumentUploadResponseModel> uploadAudioDocument({
    required String audioFilename,
    required String audioFilePath,
    required String transcriptionFilePath,
    String? transcriptionFilename,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }

    final resolvedTxtFilename = (transcriptionFilename != null &&
            transcriptionFilename.isNotEmpty)
        ? transcriptionFilename
        : '${audioFilename.replaceAll(RegExp(r'\.[^.]+$'), '')}_transcript.txt';

    try {
      final formData = FormData.fromMap({
        'audio_file': await MultipartFile.fromFile(
          audioFilePath,
          filename: audioFilename,
        ),
        'transcription_file': await MultipartFile.fromFile(
          transcriptionFilePath,
          filename: resolvedTxtFilename,
        ),
      });

      final response = await _dio.post(
        ApiConstants.uploadAudioDocument,
        data: formData,
        onSendProgress: onSendProgress,
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data != null) {
        return DocumentUploadResponseModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: 'Unexpected audio upload response status: ${response.statusCode}',
        );
      }
    } on DioException {
      rethrow;
    }
  }

  Future<VoiceMemoResponseModel> saveVoiceMemo(int durationSeconds) async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }

    return VoiceMemoResponseModel(
      id: 'memo_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Voice_Memo_${DateTime.now().millisecondsSinceEpoch}.m4a',
      type: 'audio',
      stageDescription: 'Transcribing audio vectors',
      status: 'processing',
    );
  }
}
