import '../../../core/utils/app_formatters.dart';
import '../../dashboard/repository/models/document_item.dart';
import '../api/upload_api_client.dart';
import '../models/upload_response_model.dart';
import 'models/upload_item.dart';

abstract class IUploadRepository {
  Future<List<UploadItem>> getRecentUploads();
  Future<UploadItem> uploadFile(
    String filename,
    DocumentType type, {
    String? filePath,
    int? fileSize,
    void Function(int sent, int total)? onProgress,
  });
  Future<UploadItem> uploadAudioFile({
    required String audioFilename,
    required String audioFilePath,
    required String transcriptionFilePath,
    int? fileSize,
    void Function(int sent, int total)? onProgress,
  });
  Future<List<UploadItem>> uploadBatch(
    List<UploadItem> items, {
    void Function(int sent, int total)? onProgress,
  });
  Future<UploadItem> saveVoiceMemo(int durationSeconds);
}

class UploadRepository implements IUploadRepository {
  final UploadApiClient _apiClient;

  UploadRepository({UploadApiClient? apiClient})
      : _apiClient = apiClient ?? UploadApiClient();

  @override
  Future<List<UploadItem>> getRecentUploads() async {
    final list = await _apiClient.getRecentUploads();
    return list.map(_mapUploadResponseToUploadItem).toList();
  }

  @override
  Future<UploadItem> uploadFile(
    String filename,
    DocumentType type, {
    String? filePath,
    int? fileSize,
    void Function(int sent, int total)? onProgress,
  }) async {
    final model = await _apiClient.uploadFile(
      filename,
      type.name,
      filePath: filePath,
      onSendProgress: onProgress,
    );
    if (model.status.toLowerCase() == 'failed') {
      throw Exception(
        model.message.isNotEmpty ? model.message : 'Upload failed for $filename',
      );
    }
    final item = _mapUploadResponseToUploadItem(model);
    return item.copyWith(filePath: filePath, fileSize: fileSize);
  }

  @override
  Future<UploadItem> uploadAudioFile({
    required String audioFilename,
    required String audioFilePath,
    required String transcriptionFilePath,
    int? fileSize,
    void Function(int sent, int total)? onProgress,
  }) async {
    final model = await _apiClient.uploadAudioDocument(
      audioFilename: audioFilename,
      audioFilePath: audioFilePath,
      transcriptionFilePath: transcriptionFilePath,
      onSendProgress: onProgress,
    );
    if (model.status.toLowerCase() == 'failed') {
      throw Exception(
        model.message.isNotEmpty
            ? model.message
            : 'Audio upload failed for $audioFilename',
      );
    }
    final item = _mapUploadResponseToUploadItem(model);
    return item.copyWith(
      filePath: audioFilePath,
      transcriptionFilePath: transcriptionFilePath,
      fileSize: fileSize,
    );
  }

  @override
  Future<List<UploadItem>> uploadBatch(
    List<UploadItem> items, {
    void Function(int sent, int total)? onProgress,
  }) async {
    final entries = items.map((item) => (
      filename: item.title,
      filePath: item.filePath,
      fileType: item.type.name,
    )).toList();

    final results = await _apiClient.uploadFiles(
      entries,
      onSendProgress: onProgress,
    );
    final resultMap = {for (final r in results) r.filename: r};

    return items.map((item) {
      final res = resultMap[item.title];
      if (res != null) {
        final mapped = _mapUploadResponseToUploadItem(res);
        return mapped.copyWith(filePath: item.filePath, fileSize: item.fileSize);
      }
      return item.copyWith(status: UploadProcessingStatus.completed);
    }).toList();
  }

  @override
  Future<UploadItem> saveVoiceMemo(int durationSeconds) async {
    final memo = await _apiClient.saveVoiceMemo(durationSeconds);
    return UploadItem(
      id: memo.id,
      title: memo.title,
      type: DocumentType.audio,
      stageDescription: memo.stageDescription,
      status: _mapStatus(memo.status),
    );
  }

  UploadItem _mapUploadResponseToUploadItem(DocumentUploadResponseModel model) {
    final sizeDesc = model.sizeBytes > 0
        ? AppFormatters.formatBytes(model.sizeBytes)
        : model.message;
    return UploadItem(
      id: model.resolvedId.isNotEmpty
          ? model.resolvedId
          : 'up_${DateTime.now().millisecondsSinceEpoch}',
      title: model.filename,
      type: _inferDocType(model.filename, model.contentType),
      stageDescription: sizeDesc,
      status: _mapStatus(model.status),
      fileSize: model.sizeBytes > 0 ? model.sizeBytes : null,
    );
  }

  DocumentType _inferDocType(String filename, String contentType) {
    final lower = filename.toLowerCase();
    if (contentType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return DocumentType.image;
    }
    if (contentType.startsWith('audio/') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.ogg') ||
        lower.endsWith('.flac')) {
      return DocumentType.audio;
    }
    if (lower.endsWith('.docx') || lower.endsWith('.doc')) {
      return DocumentType.docx;
    }
    return DocumentType.pdf;
  }

  UploadProcessingStatus _mapStatus(String statusStr) {
    switch (statusStr.toLowerCase()) {
      case 'completed':
      case 'uploaded':
        return UploadProcessingStatus.completed;
      case 'failed':
        return UploadProcessingStatus.failed;
      case 'queued':
        return UploadProcessingStatus.queued;
      case 'processing':
      default:
        return UploadProcessingStatus.processing;
    }
  }
}
