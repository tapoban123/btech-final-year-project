import 'package:equatable/equatable.dart';
import '../../dashboard/repository/models/document_item.dart';
import '../repository/models/upload_item.dart';

abstract class UploadEvent extends Equatable {
  const UploadEvent();

  @override
  List<Object?> get props => [];
}

class LoadUploadData extends UploadEvent {
  const LoadUploadData();
}

class SelectedFileInfo extends Equatable {
  final String filename;
  final DocumentType type;
  final String? filePath;
  final int? fileSize;

  const SelectedFileInfo({
    required this.filename,
    required this.type,
    this.filePath,
    this.fileSize,
  });

  @override
  List<Object?> get props => [filename, type, filePath, fileSize];
}

class TriggerFileUpload extends UploadEvent {
  final String filename;
  final DocumentType type;
  final String? filePath;
  final int? fileSize;

  const TriggerFileUpload({
    required this.filename,
    required this.type,
    this.filePath,
    this.fileSize,
  });

  @override
  List<Object?> get props => [filename, type, filePath, fileSize];
}

class TriggerMultipleFilesUpload extends UploadEvent {
  final List<SelectedFileInfo> files;

  const TriggerMultipleFilesUpload(this.files);

  @override
  List<Object?> get props => [files];
}

class OpenVoiceRecorder extends UploadEvent {
  const OpenVoiceRecorder();
}

class StartVoiceRecording extends UploadEvent {
  const StartVoiceRecording();
}

class UpdateVoiceAmplitude extends UploadEvent {
  final double amplitude;

  const UpdateVoiceAmplitude(this.amplitude);

  @override
  List<Object?> get props => [amplitude];
}

class CancelVoiceRecording extends UploadEvent {
  const CancelVoiceRecording();
}

class StopAndSaveVoiceRecording extends UploadEvent {
  const StopAndSaveVoiceRecording();
}

class UpdateRecordingDuration extends UploadEvent {
  final int seconds;

  const UpdateRecordingDuration(this.seconds);

  @override
  List<Object?> get props => [seconds];
}

class RemoveUploadItem extends UploadEvent {
  final String itemId;

  const RemoveUploadItem(this.itemId);

  @override
  List<Object?> get props => [itemId];
}

class ConfirmAndUploadAll extends UploadEvent {
  const ConfirmAndUploadAll();
}

class TranscribeAudioItem extends UploadEvent {
  final String itemId;
  final String audioPath;

  const TranscribeAudioItem({
    required this.itemId,
    required this.audioPath,
  });

  @override
  List<Object?> get props => [itemId, audioPath];
}

class UpdateModelDownloadProgress extends UploadEvent {
  final int received;
  final int total;

  const UpdateModelDownloadProgress({
    required this.received,
    required this.total,
  });

  @override
  List<Object?> get props => [received, total];
}

class AudioTranscriptionCompleted extends UploadEvent {
  final String itemId;
  final String txtFilePath;
  final String text;

  const AudioTranscriptionCompleted({
    required this.itemId,
    required this.txtFilePath,
    required this.text,
  });

  @override
  List<Object?> get props => [itemId, txtFilePath, text];
}

class AudioTranscriptionFailed extends UploadEvent {
  final String itemId;
  final String error;

  const AudioTranscriptionFailed({
    required this.itemId,
    required this.error,
  });

  @override
  List<Object?> get props => [itemId, error];
}

class UploadItemProgressUpdated extends UploadEvent {
  final String itemId;
  final double progress;

  const UploadItemProgressUpdated({
    required this.itemId,
    required this.progress,
  });

  @override
  List<Object?> get props => [itemId, progress];
}

class SingleItemUploadCompleted extends UploadEvent {
  final String itemId;
  final UploadItem item;

  const SingleItemUploadCompleted({
    required this.itemId,
    required this.item,
  });

  @override
  List<Object?> get props => [itemId, item];
}

class SingleItemUploadFailed extends UploadEvent {
  final String itemId;
  final String error;

  const SingleItemUploadFailed({
    required this.itemId,
    required this.error,
  });

  @override
  List<Object?> get props => [itemId, error];
}
