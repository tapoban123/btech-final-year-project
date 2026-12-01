import 'dart:async';
import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/app_formatters.dart';
import '../../dashboard/repository/models/document_item.dart';
import '../repository/models/upload_item.dart';
import '../repository/upload_repository.dart';
import '../services/audio_recording_service.dart';
import '../services/whisper_transcription_service.dart';
import 'upload_event.dart';
import 'upload_state.dart';

class UploadBloc extends Bloc<UploadEvent, UploadState> {
  final IUploadRepository _repository;
  final IAudioRecordingService _audioRecordingService;
  final IWhisperTranscriptionService _transcriptionService;
  StreamSubscription<double>? _amplitudeSubscription;
  Timer? _recordingTimer;

  UploadBloc({
    IUploadRepository? repository,
    IAudioRecordingService? audioRecordingService,
    IWhisperTranscriptionService? transcriptionService,
  })  : _repository = repository ?? UploadRepository(),
        _audioRecordingService =
            audioRecordingService ?? AudioRecordingService(),
        _transcriptionService =
            transcriptionService ?? WhisperTranscriptionService(),
        super(const UploadState()) {
    on<LoadUploadData>(_onLoadUploadData);
    on<TriggerFileUpload>(_onTriggerFileUpload);
    on<TriggerMultipleFilesUpload>(_onTriggerMultipleFilesUpload);
    on<RemoveUploadItem>(_onRemoveUploadItem);
    on<ConfirmAndUploadAll>(_onConfirmAndUploadAll);
    on<OpenVoiceRecorder>(_onOpenVoiceRecorder);
    on<StartVoiceRecording>(_onStartVoiceRecording);
    on<UpdateVoiceAmplitude>(_onUpdateVoiceAmplitude);
    on<CancelVoiceRecording>(_onCancelVoiceRecording);
    on<StopAndSaveVoiceRecording>(_onStopAndSaveVoiceRecording);
    on<UpdateRecordingDuration>(_onUpdateRecordingDuration);
    on<TranscribeAudioItem>(_onTranscribeAudioItem);
    on<UpdateModelDownloadProgress>(_onUpdateModelDownloadProgress);
    on<AudioTranscriptionCompleted>(_onAudioTranscriptionCompleted);
    on<AudioTranscriptionFailed>(_onAudioTranscriptionFailed);
    on<UploadItemProgressUpdated>(_onUploadItemProgressUpdated);
    on<SingleItemUploadCompleted>(_onSingleItemUploadCompleted);
    on<SingleItemUploadFailed>(_onSingleItemUploadFailed);
  }

  Future<void> _onLoadUploadData(
    LoadUploadData event,
    Emitter<UploadState> emit,
  ) async {
    emit(state.copyWith(status: UploadScreenStatus.loading));
    try {
      final uploads = await _repository.getRecentUploads();
      emit(state.copyWith(
        status: UploadScreenStatus.success,
        recentUploads: uploads,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: UploadScreenStatus.failure,
        errorMessage: e.toString(),
      ));
    }
  }

  void _onTriggerFileUpload(
    TriggerFileUpload event,
    Emitter<UploadState> emit,
  ) {
    final isAudio = event.type == DocumentType.audio &&
        event.filePath != null &&
        event.filePath!.isNotEmpty;
    final sizeDesc = event.fileSize != null
        ? AppFormatters.formatBytes(event.fileSize!)
        : '';
    final stagedItem = UploadItem(
      id: 'staged_${event.filename}_${DateTime.now().microsecondsSinceEpoch}',
      title: event.filename,
      type: event.type,
      stageDescription: sizeDesc,
      status: UploadProcessingStatus.queued,
      filePath: event.filePath,
      fileSize: event.fileSize,
      isTranscribing: isAudio,
    );
    final updatedList = List.of(state.recentUploads)..insert(0, stagedItem);
    emit(state.copyWith(
      recentUploads: updatedList,
      status: UploadScreenStatus.success,
    ));
    if (isAudio) {
      add(TranscribeAudioItem(
        itemId: stagedItem.id,
        audioPath: event.filePath!,
      ));
    }
  }

  void _onTriggerMultipleFilesUpload(
    TriggerMultipleFilesUpload event,
    Emitter<UploadState> emit,
  ) {
    if (event.files.isEmpty) return;
    final audioItemsToTranscribe = <(String, String)>[];
    final stagedItems = event.files.map((file) {
      final isAudio = file.type == DocumentType.audio &&
          file.filePath != null &&
          file.filePath!.isNotEmpty;
      final sizeDesc = file.fileSize != null
          ? AppFormatters.formatBytes(file.fileSize!)
          : '';
      final itemId =
          'staged_${file.filename}_${DateTime.now().microsecondsSinceEpoch}';
      if (isAudio) {
        audioItemsToTranscribe.add((itemId, file.filePath!));
      }
      return UploadItem(
        id: itemId,
        title: file.filename,
        type: file.type,
        stageDescription: sizeDesc,
        status: UploadProcessingStatus.queued,
        filePath: file.filePath,
        fileSize: file.fileSize,
        isTranscribing: isAudio,
      );
    }).toList();
    final updatedList = List.of(state.recentUploads)..insertAll(0, stagedItems);
    emit(state.copyWith(
      recentUploads: updatedList,
      status: UploadScreenStatus.success,
    ));
    for (final item in audioItemsToTranscribe) {
      add(TranscribeAudioItem(itemId: item.$1, audioPath: item.$2));
    }
  }

  void _onRemoveUploadItem(
    RemoveUploadItem event,
    Emitter<UploadState> emit,
  ) {
    final updatedList =
        state.recentUploads.where((item) => item.id != event.itemId).toList();
    emit(state.copyWith(
      recentUploads: updatedList,
    ));
  }

  Future<void> _onConfirmAndUploadAll(
    ConfirmAndUploadAll event,
    Emitter<UploadState> emit,
  ) async {
    if (state.recentUploads.any((item) => item.isTranscribing)) {
      emit(state.copyWith(
        status: UploadScreenStatus.failure,
        errorMessage:
            'Please wait for audio transcription to finish before uploading.',
      ));
      return;
    }

    final itemsToUpload = state.recentUploads
        .where((item) => item.status != UploadProcessingStatus.completed)
        .toList();

    if (itemsToUpload.isEmpty) {
      return;
    }

    // Transition eligible items to processing with initial progress 0%
    emit(state.copyWith(
      isUploading: true,
      status: UploadScreenStatus.loading,
      hasUploadedFiles: false,
      recentUploads: state.recentUploads.map((item) {
        if (itemsToUpload.any((u) => u.id == item.id)) {
          return item.copyWith(
            status: UploadProcessingStatus.processing,
            progress: 0.0,
          );
        }
        return item;
      }).toList(),
    ));

    // Launch parallel uploads. Each item emits progress and completion independently.
    for (final item in itemsToUpload) {
      () async {
        try {
          void handleProgress(int sent, int total) {
            if (total > 0) {
              final progress = (sent / total).clamp(0.0, 1.0);
              add(UploadItemProgressUpdated(
                itemId: item.id,
                progress: progress,
              ));
            }
          }

          final UploadItem result;
          if (item.type == DocumentType.audio) {
            if (item.filePath == null ||
                item.filePath!.isEmpty ||
                item.transcriptionFilePath == null ||
                item.transcriptionFilePath!.isEmpty) {
              add(SingleItemUploadFailed(
                itemId: item.id,
                error:
                    'Audio "${item.title}" requires a completed transcription before uploading.',
              ));
              return;
            }
            result = await _repository.uploadAudioFile(
              audioFilename: item.title,
              audioFilePath: item.filePath!,
              transcriptionFilePath: item.transcriptionFilePath!,
              fileSize: item.fileSize,
              onProgress: handleProgress,
            );
          } else {
            result = await _repository.uploadFile(
              item.title,
              item.type,
              filePath: item.filePath,
              fileSize: item.fileSize,
              onProgress: handleProgress,
            );
          }

          add(SingleItemUploadCompleted(
            itemId: item.id,
            item: result,
          ));
        } catch (e) {
          add(SingleItemUploadFailed(
            itemId: item.id,
            error: e.toString(),
          ));
        }
      }();
    }
  }

  void _onUploadItemProgressUpdated(
    UploadItemProgressUpdated event,
    Emitter<UploadState> emit,
  ) {
    final updatedList = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        return item.copyWith(
          progress: event.progress,
        );
      }
      return item;
    }).toList();

    emit(state.copyWith(recentUploads: updatedList));
  }

  void _onSingleItemUploadCompleted(
    SingleItemUploadCompleted event,
    Emitter<UploadState> emit,
  ) {
    final updatedList = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        return item.copyWith(
          status: UploadProcessingStatus.completed,
          progress: 1.0,
        );
      }
      return item;
    }).toList();

    final remainingProcessing = updatedList
        .where((i) => i.status == UploadProcessingStatus.processing)
        .length;

    final completedCount = updatedList
        .where((i) => i.status == UploadProcessingStatus.completed)
        .length;

    if (remainingProcessing == 0) {
      emit(state.copyWith(
        isUploading: false,
        status: completedCount > 0
            ? UploadScreenStatus.success
            : UploadScreenStatus.failure,
        recentUploads: updatedList,
        hasUploadedFiles: completedCount > 0,
        uploadedCount: completedCount,
        errorMessage: completedCount == 0
            ? 'Upload failed for selected files'
            : null,
      ));
    } else {
      emit(state.copyWith(recentUploads: updatedList));
    }
  }

  void _onSingleItemUploadFailed(
    SingleItemUploadFailed event,
    Emitter<UploadState> emit,
  ) {
    final updatedList = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        return item.copyWith(
          status: UploadProcessingStatus.failed,
        );
      }
      return item;
    }).toList();

    final remainingProcessing = updatedList
        .where((i) => i.status == UploadProcessingStatus.processing)
        .length;

    final completedCount = updatedList
        .where((i) => i.status == UploadProcessingStatus.completed)
        .length;

    if (remainingProcessing == 0) {
      emit(state.copyWith(
        isUploading: false,
        status: completedCount > 0
            ? UploadScreenStatus.success
            : UploadScreenStatus.failure,
        recentUploads: updatedList,
        hasUploadedFiles: completedCount > 0,
        uploadedCount: completedCount,
        errorMessage: completedCount == 0 ? event.error : null,
      ));
    } else {
      emit(state.copyWith(recentUploads: updatedList));
    }
  }

  void _onOpenVoiceRecorder(
    OpenVoiceRecorder event,
    Emitter<UploadState> emit,
  ) {
    emit(state.copyWith(
      isRecordingCardVisible: true,
      isRecording: false,
      recordingDurationSeconds: 0,
      currentAmplitude: 0.0,
      speechDetectionMessage: 'Listening...',
    ));
  }

  Future<void> _onStartVoiceRecording(
    StartVoiceRecording event,
    Emitter<UploadState> emit,
  ) async {
    try {
      final hasPermission = await _audioRecordingService.hasPermission();
      if (!hasPermission) {
        emit(state.copyWith(
          status: UploadScreenStatus.failure,
          errorMessage:
              'Microphone permission is required to record voice notes',
        ));
        return;
      }

      await _audioRecordingService.start();

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        add(UpdateRecordingDuration(state.recordingDurationSeconds + 1));
      });

      await _amplitudeSubscription?.cancel();
      _amplitudeSubscription = _audioRecordingService.onAmplitudeChanged.listen(
        (amp) => add(UpdateVoiceAmplitude(amp)),
      );

      emit(state.copyWith(
        isRecordingCardVisible: true,
        isRecording: true,
        recordingDurationSeconds: 0,
        currentAmplitude: 0.15,
        speechDetectionMessage: 'Listening...',
      ));
    } catch (e) {
      emit(state.copyWith(
        status: UploadScreenStatus.failure,
        errorMessage: 'Failed to start recording: ${e.toString()}',
      ));
    }
  }

  void _onUpdateVoiceAmplitude(
    UpdateVoiceAmplitude event,
    Emitter<UploadState> emit,
  ) {
    if (!state.isRecording) return;
    emit(state.copyWith(currentAmplitude: event.amplitude));
  }

  Future<void> _onCancelVoiceRecording(
    CancelVoiceRecording event,
    Emitter<UploadState> emit,
  ) async {
    _recordingTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;
    await _audioRecordingService.cancel();
    emit(state.copyWith(
      isRecording: false,
      isRecordingCardVisible: false,
      recordingDurationSeconds: 0,
      currentAmplitude: 0.0,
    ));
  }

  Future<void> _onStopAndSaveVoiceRecording(
    StopAndSaveVoiceRecording event,
    Emitter<UploadState> emit,
  ) async {
    _recordingTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;
    emit(state.copyWith(isRecording: false));

    try {
      final filePath = await _audioRecordingService.stop();
      final isAudioValid = filePath != null && filePath.isNotEmpty;
      int? fileSize;
      var hasEmptyFile = false;
      if (isAudioValid) {
        final recordedFile = File(filePath);
        if (recordedFile.existsSync()) {
          fileSize = recordedFile.lengthSync();
          hasEmptyFile = fileSize == 0;
        }
      }

      if (!isAudioValid || hasEmptyFile) {
        emit(state.copyWith(
          isRecordingCardVisible: false,
          recordingDurationSeconds: 0,
          currentAmplitude: 0.0,
          status: UploadScreenStatus.failure,
          errorMessage:
              'No audio recording was captured. Check microphone access and try again.',
        ));
        return;
      }

      final memoId = 'voice_${DateTime.now().millisecondsSinceEpoch}';
      final title =
          'Voice_Recording_${DateTime.now().millisecondsSinceEpoch}.wav';
      final sizeDesc = (fileSize != null && fileSize > 0)
          ? AppFormatters.formatBytes(fileSize)
          : '';

      final stagedMemo = UploadItem(
        id: memoId,
        title: title,
        type: DocumentType.audio,
        stageDescription: sizeDesc,
        status: UploadProcessingStatus.queued,
        filePath: filePath,
        fileSize: fileSize,
        isTranscribing: true,
      );

      final updated = List.of(state.recentUploads)..insert(0, stagedMemo);
      emit(state.copyWith(
        isRecordingCardVisible: false,
        recordingDurationSeconds: 0,
        currentAmplitude: 0.0,
        recentUploads: updated,
        status: UploadScreenStatus.success,
      ));

      add(TranscribeAudioItem(itemId: memoId, audioPath: filePath));
    } catch (e) {
      emit(state.copyWith(
        status: UploadScreenStatus.failure,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onTranscribeAudioItem(
    TranscribeAudioItem event,
    Emitter<UploadState> emit,
  ) async {
    // 1. Mark item as transcribing
    final currentList = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        return item.copyWith(
          isTranscribing: true,
        );
      }
      return item;
    }).toList();
    emit(state.copyWith(recentUploads: currentList));

    try {
      // 2. Check if model exists
      final isDownloaded = await _transcriptionService.isModelDownloaded();
      if (!isDownloaded) {
        emit(state.copyWith(
          isDownloadingModel: true,
          modelDownloadProgress: 0.0,
          modelBytesReceived: 0,
          modelTotalBytes: 0,
        ));

        await _transcriptionService.downloadModel(
          onProgress: (received, total) {
            add(UpdateModelDownloadProgress(
              received: received,
              total: total,
            ));
          },
        );

        emit(state.copyWith(
          isDownloadingModel: false,
          modelDownloadProgress: 1.0,
        ));
      }

      // 3. Run transcription via native C++ whisper engine
      final txtFile = await _transcriptionService.transcribeAudioToFile(
        event.audioPath,
        language: 'auto',
      );

      final content = await txtFile.readAsString();

      add(AudioTranscriptionCompleted(
        itemId: event.itemId,
        txtFilePath: txtFile.path,
        text: content,
      ));
    } catch (e) {
      add(AudioTranscriptionFailed(
        itemId: event.itemId,
        error: e.toString(),
      ));
    }
  }

  void _onUpdateModelDownloadProgress(
    UpdateModelDownloadProgress event,
    Emitter<UploadState> emit,
  ) {
    final progress = event.total > 0 ? (event.received / event.total) : 0.0;
    emit(state.copyWith(
      isDownloadingModel: true,
      modelDownloadProgress: progress.clamp(0.0, 1.0),
      modelBytesReceived: event.received,
      modelTotalBytes: event.total,
    ));
  }

  void _onAudioTranscriptionCompleted(
    AudioTranscriptionCompleted event,
    Emitter<UploadState> emit,
  ) {
    final updated = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        final originalSizeDesc = (item.fileSize != null && item.fileSize! > 0)
            ? AppFormatters.formatBytes(item.fileSize!)
            : '';
        return item.copyWith(
          isTranscribing: false,
          transcriptionFilePath: event.txtFilePath,
          transcriptionText: event.text,
          stageDescription: originalSizeDesc,
        );
      }
      return item;
    }).toList();

    emit(state.copyWith(
      recentUploads: updated,
      isDownloadingModel: false,
    ));
  }

  void _onAudioTranscriptionFailed(
    AudioTranscriptionFailed event,
    Emitter<UploadState> emit,
  ) {
    final updated = state.recentUploads.map((item) {
      if (item.id == event.itemId) {
        return item.copyWith(
          isTranscribing: false,
        );
      }
      return item;
    }).toList();

    emit(state.copyWith(
      recentUploads: updated,
      isDownloadingModel: false,
      status: UploadScreenStatus.failure,
      errorMessage: 'Audio transcription failed: ${event.error}',
    ));
  }

  void _onUpdateRecordingDuration(
    UpdateRecordingDuration event,
    Emitter<UploadState> emit,
  ) {
    emit(state.copyWith(recordingDurationSeconds: event.seconds));
  }

  @override
  Future<void> close() {
    _recordingTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _audioRecordingService.dispose();
    return super.close();
  }
}
