import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/upload/blocs/upload_bloc.dart';
import 'package:mobile_app/features/upload/blocs/upload_event.dart';
import 'package:mobile_app/features/upload/blocs/upload_state.dart';
import 'package:mobile_app/features/upload/repository/models/upload_item.dart';
import 'package:mobile_app/features/upload/repository/upload_repository.dart';

import 'dart:io';
import 'package:mobile_app/features/upload/services/audio_recording_service.dart';
import 'package:mobile_app/features/upload/services/whisper_transcription_service.dart';

class MockUploadRepository extends Mock implements IUploadRepository {}

class MockAudioRecordingService extends Mock implements IAudioRecordingService {}

class MockWhisperTranscriptionService extends Mock
    implements IWhisperTranscriptionService {}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerFallbackValue(DocumentType.pdf);
  });

  late MockUploadRepository mockRepository;
  late MockAudioRecordingService mockAudioService;
  late MockWhisperTranscriptionService mockTranscriptionService;

  final sampleUploads = [
    const UploadItem(
      id: 'up_1',
      title: 'Contract.pdf',
      type: DocumentType.pdf,
      stageDescription: 'Processing',
      status: UploadProcessingStatus.processing,
    ),
  ];

  setUp(() {
    mockRepository = MockUploadRepository();
    mockAudioService = MockAudioRecordingService();
    mockTranscriptionService = MockWhisperTranscriptionService();
    when(() => mockAudioService.hasPermission()).thenAnswer((_) async => true);
    when(() => mockAudioService.start(path: any(named: 'path')))
        .thenAnswer((_) async {});
    when(() => mockAudioService.stop())
        .thenAnswer((_) async => '/tmp/voice.m4a');
    when(() => mockAudioService.cancel()).thenAnswer((_) async {});
    when(() => mockAudioService.onAmplitudeChanged)
        .thenAnswer((_) => const Stream.empty());
    when(() => mockAudioService.isRecording()).thenAnswer((_) async => false);
    when(() => mockTranscriptionService.isModelDownloaded())
        .thenAnswer((_) async => true);
    when(() => mockTranscriptionService.transcribeAudioToFile(any(),
            language: any(named: 'language')))
        .thenAnswer((_) async => File('/tmp/transcription.txt'));
  });

  group('UploadBloc Tests', () {
    test('initial state defaults', () {
      final bloc = UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      );
      expect(bloc.state.status, UploadScreenStatus.initial);
      expect(bloc.state.recentUploads, isEmpty);
      expect(bloc.state.isRecordingCardVisible, isFalse);
      expect(bloc.state.isRecording, isFalse);
      expect(bloc.state.recordingDurationSeconds, 0);
      expect(bloc.state.formattedDuration, '00:00');
    });

    blocTest<UploadBloc, UploadState>(
      'emits [loading, success] when LoadUploadData succeeds',
      build: () {
        when(() => mockRepository.getRecentUploads())
            .thenAnswer((_) async => sampleUploads);
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      act: (bloc) => bloc.add(const LoadUploadData()),
      expect: () => [
        const UploadState(status: UploadScreenStatus.loading),
        UploadState(
          status: UploadScreenStatus.success,
          recentUploads: sampleUploads,
        ),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'emits [loading, failure] when LoadUploadData throws',
      build: () {
        when(() => mockRepository.getRecentUploads())
            .thenThrow(Exception('Failed to load uploads'));
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      act: (bloc) => bloc.add(const LoadUploadData()),
      expect: () => [
        const UploadState(status: UploadScreenStatus.loading),
        predicate<UploadState>((s) =>
            s.status == UploadScreenStatus.failure && s.errorMessage != null),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'stages new item as queued when TriggerFileUpload is dispatched',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => UploadState(recentUploads: sampleUploads),
      act: (bloc) => bloc.add(
        const TriggerFileUpload(filename: 'New.pdf', type: DocumentType.pdf),
      ),
      expect: () => [
        predicate<UploadState>((s) =>
            s.recentUploads.length == 2 &&
            s.recentUploads.first.title == 'New.pdf' &&
            s.recentUploads.first.status == UploadProcessingStatus.queued &&
            s.status == UploadScreenStatus.success),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'stages all items as queued when TriggerMultipleFilesUpload is dispatched',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => const UploadState(recentUploads: []),
      act: (bloc) => bloc.add(
        const TriggerMultipleFilesUpload([
          SelectedFileInfo(filename: 'photo1.png', type: DocumentType.image),
          SelectedFileInfo(filename: 'photo2.jpg', type: DocumentType.image),
          SelectedFileInfo(filename: 'doc.pdf', type: DocumentType.pdf),
        ]),
      ),
      expect: () => [
        predicate<UploadState>((s) =>
            s.recentUploads.length == 3 &&
            s.recentUploads.any((u) => u.title == 'photo1.png' && u.status == UploadProcessingStatus.queued) &&
            s.recentUploads.any((u) => u.title == 'photo2.jpg' && u.status == UploadProcessingStatus.queued) &&
            s.recentUploads.any((u) => u.title == 'doc.pdf' && u.status == UploadProcessingStatus.queued) &&
            s.status == UploadScreenStatus.success),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'removes item from list on RemoveUploadItem',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => UploadState(recentUploads: sampleUploads),
      act: (bloc) => bloc.add(const RemoveUploadItem('up_1')),
      expect: () => [
        const UploadState(recentUploads: []),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'uploads queued items in parallel on ConfirmAndUploadAll',
      build: () {
        when(() => mockRepository.uploadFile(
              any(),
              any(),
              filePath: any(named: 'filePath'),
              fileSize: any(named: 'fileSize'),
              onProgress: any(named: 'onProgress'),
            )).thenAnswer(
          (inv) async => UploadItem(
            id: 'confirmed_${inv.positionalArguments[0]}',
            title: inv.positionalArguments[0] as String,
            type: inv.positionalArguments[1] as DocumentType,
            stageDescription: 'Uploaded',
            status: UploadProcessingStatus.completed,
          ),
        );
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'q_1',
            title: 'doc1.pdf',
            type: DocumentType.pdf,
            stageDescription: 'Ready to upload',
            status: UploadProcessingStatus.queued,
          ),
          UploadItem(
            id: 'q_2',
            title: 'doc2.pdf',
            type: DocumentType.pdf,
            stageDescription: 'Ready to upload',
            status: UploadProcessingStatus.queued,
          ),
        ],
      ),
      act: (bloc) => bloc.add(const ConfirmAndUploadAll()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isUploading &&
            s.status == UploadScreenStatus.loading &&
            s.recentUploads.every((u) => u.status == UploadProcessingStatus.processing)),
        predicate<UploadState>((s) =>
            s.isUploading &&
            s.recentUploads.any((u) => u.status == UploadProcessingStatus.completed)),
        predicate<UploadState>((s) =>
            !s.isUploading &&
            s.status == UploadScreenStatus.success &&
            s.recentUploads.every((u) => u.status == UploadProcessingStatus.completed)),
      ],
      verify: (_) {
        verify(() => mockRepository.uploadFile('doc1.pdf', DocumentType.pdf, onProgress: any(named: 'onProgress'))).called(1);
        verify(() => mockRepository.uploadFile('doc2.pdf', DocumentType.pdf, onProgress: any(named: 'onProgress'))).called(1);
      },
    );

    blocTest<UploadBloc, UploadState>(
      'handles upload failure on ConfirmAndUploadAll',
      build: () {
        when(() => mockRepository.uploadFile(
              any(),
              any(),
              filePath: any(named: 'filePath'),
              fileSize: any(named: 'fileSize'),
              onProgress: any(named: 'onProgress'),
            )).thenThrow(Exception('Network error during upload'));
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'q_1',
            title: 'doc1.pdf',
            type: DocumentType.pdf,
            stageDescription: 'Ready to upload',
            status: UploadProcessingStatus.queued,
          ),
        ],
      ),
      act: (bloc) => bloc.add(const ConfirmAndUploadAll()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isUploading &&
            s.status == UploadScreenStatus.loading &&
            s.recentUploads.first.status == UploadProcessingStatus.processing),
        predicate<UploadState>((s) =>
            !s.isUploading &&
            s.status == UploadScreenStatus.failure &&
            s.errorMessage != null),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'uploads paired audio + transcription via uploadAudioFile on ConfirmAndUploadAll',
      build: () {
        when(() => mockRepository.uploadAudioFile(
              audioFilename: 'Voice_Memo.wav',
              audioFilePath: '/tmp/Voice_Memo.wav',
              transcriptionFilePath: '/tmp/Voice_Memo_transcript.txt',
              fileSize: 1024,
              onProgress: any(named: 'onProgress'),
            )).thenAnswer(
          (_) async => const UploadItem(
            id: 'audio_srv_1',
            title: 'Voice_Memo.wav',
            type: DocumentType.audio,
            stageDescription: 'Uploaded',
            status: UploadProcessingStatus.completed,
            filePath: '/tmp/Voice_Memo.wav',
            transcriptionFilePath: '/tmp/Voice_Memo_transcript.txt',
            fileSize: 1024,
          ),
        );
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'voice_1',
            title: 'Voice_Memo.wav',
            type: DocumentType.audio,
            stageDescription: '1 KB',
            status: UploadProcessingStatus.queued,
            filePath: '/tmp/Voice_Memo.wav',
            transcriptionFilePath: '/tmp/Voice_Memo_transcript.txt',
            fileSize: 1024,
          ),
        ],
      ),
      act: (bloc) => bloc.add(const ConfirmAndUploadAll()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isUploading &&
            s.status == UploadScreenStatus.loading &&
            s.recentUploads.first.status == UploadProcessingStatus.processing),
        predicate<UploadState>((s) =>
            !s.isUploading &&
            s.status == UploadScreenStatus.success &&
            s.hasUploadedFiles &&
            s.uploadedCount == 1 &&
            s.recentUploads.first.status == UploadProcessingStatus.completed),
      ],
      verify: (_) {
        verify(() => mockRepository.uploadAudioFile(
              audioFilename: 'Voice_Memo.wav',
              audioFilePath: '/tmp/Voice_Memo.wav',
              transcriptionFilePath: '/tmp/Voice_Memo_transcript.txt',
              fileSize: 1024,
              onProgress: any(named: 'onProgress'),
            )).called(1);
      },
    );

    blocTest<UploadBloc, UploadState>(
      'emits failure when ConfirmAndUploadAll is tapped while audio is still transcribing',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'voice_transcribing',
            title: 'Live_Memo.wav',
            type: DocumentType.audio,
            stageDescription: 'Transcribing audio...',
            status: UploadProcessingStatus.queued,
            isTranscribing: true,
            filePath: '/tmp/Live_Memo.wav',
          ),
        ],
      ),
      act: (bloc) => bloc.add(const ConfirmAndUploadAll()),
      expect: () => [
        predicate<UploadState>((s) =>
            !s.isUploading &&
            s.status == UploadScreenStatus.failure &&
            s.errorMessage!.contains('wait for audio transcription')),
      ],
      verify: (_) {
        verifyNever(() => mockRepository.uploadAudioFile(
              audioFilename: any(named: 'audioFilename'),
              audioFilePath: any(named: 'audioFilePath'),
              transcriptionFilePath: any(named: 'transcriptionFilePath'),
              fileSize: any(named: 'fileSize'),
              onProgress: any(named: 'onProgress'),
            ));
      },
    );

    blocTest<UploadBloc, UploadState>(
      'fails audio upload when transcriptionFilePath is missing',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'voice_no_txt',
            title: 'Voice_Memo.wav',
            type: DocumentType.audio,
            stageDescription: 'Transcription failed',
            status: UploadProcessingStatus.queued,
            filePath: '/tmp/Voice_Memo.wav',
          ),
        ],
      ),
      act: (bloc) => bloc.add(const ConfirmAndUploadAll()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isUploading &&
            s.status == UploadScreenStatus.loading &&
            s.recentUploads.first.status == UploadProcessingStatus.processing),
        predicate<UploadState>((s) =>
            !s.isUploading &&
            s.status == UploadScreenStatus.failure &&
            s.recentUploads.first.status == UploadProcessingStatus.failed &&
            s.errorMessage!.contains('requires a completed transcription')),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'opens voice recorder card on OpenVoiceRecorder',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      act: (bloc) => bloc.add(const OpenVoiceRecorder()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isRecordingCardVisible &&
            !s.isRecording &&
            s.recordingDurationSeconds == 0),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'starts voice recording when permission is granted',
      build: () {
        when(() => mockAudioService.hasPermission()).thenAnswer((_) async => true);
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      act: (bloc) => bloc.add(const StartVoiceRecording()),
      expect: () => [
        predicate<UploadState>((s) =>
            s.isRecordingCardVisible &&
            s.isRecording &&
            s.recordingDurationSeconds == 0 &&
            s.currentAmplitude > 0),
      ],
      verify: (_) {
        verify(() => mockAudioService.hasPermission()).called(1);
        verify(() => mockAudioService.start(path: any(named: 'path'))).called(1);
      },
    );

    blocTest<UploadBloc, UploadState>(
      'emits failure when microphone permission is denied',
      build: () {
        when(() => mockAudioService.hasPermission()).thenAnswer((_) async => false);
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
        );
      },
      act: (bloc) => bloc.add(const StartVoiceRecording()),
      expect: () => [
        predicate<UploadState>((s) =>
            !s.isRecording &&
            s.status == UploadScreenStatus.failure &&
            s.errorMessage!.contains('Microphone permission')),
      ],
      verify: (_) {
        verifyNever(() => mockAudioService.start(path: any(named: 'path')));
      },
    );

    blocTest<UploadBloc, UploadState>(
      'updates voice amplitude when actively recording',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => const UploadState(isRecording: true),
      act: (bloc) => bloc.add(const UpdateVoiceAmplitude(0.85)),
      expect: () => [
        const UploadState(isRecording: true, currentAmplitude: 0.85),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'cancels voice recording and resets state',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      seed: () => const UploadState(
        isRecordingCardVisible: true,
        isRecording: true,
        recordingDurationSeconds: 45,
        currentAmplitude: 0.7,
      ),
      act: (bloc) => bloc.add(const CancelVoiceRecording()),
      expect: () => [
        const UploadState(
          isRecording: false,
          isRecordingCardVisible: false,
          recordingDurationSeconds: 0,
          currentAmplitude: 0.0,
        ),
      ],
      verify: (_) {
        verify(() => mockAudioService.cancel()).called(1);
      },
    );

    blocTest<UploadBloc, UploadState>(
      'stops recording, saves voice memo, and stages it into recentUploads',
      build: () {
        when(() => mockAudioService.stop())
            .thenAnswer((_) async => '/tmp/memo.wav');
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
          transcriptionService: mockTranscriptionService,
        );
      },
      seed: () => const UploadState(
        isRecordingCardVisible: true,
        isRecording: true,
        recordingDurationSeconds: 60,
      ),
      act: (bloc) => bloc.add(const StopAndSaveVoiceRecording()),
      expect: () => [
        const UploadState(
          isRecordingCardVisible: true,
          isRecording: false,
          recordingDurationSeconds: 60,
        ),
        predicate<UploadState>((s) =>
            !s.isRecording &&
            !s.isRecordingCardVisible &&
            s.recordingDurationSeconds == 0 &&
            s.recentUploads.first.type == DocumentType.audio &&
            s.recentUploads.first.isTranscribing &&
            s.status == UploadScreenStatus.success),
      ],
      verify: (_) {
        verify(() => mockAudioService.stop()).called(1);
      },
    );

    blocTest<UploadBloc, UploadState>(
      'UpdateModelDownloadProgress updates download progress in state',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
        transcriptionService: mockTranscriptionService,
      ),
      act: (bloc) => bloc.add(const UpdateModelDownloadProgress(
        received: 50,
        total: 100,
      )),
      expect: () => [
        const UploadState(
          isDownloadingModel: true,
          modelDownloadProgress: 0.5,
          modelBytesReceived: 50,
          modelTotalBytes: 100,
        ),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'AudioTranscriptionCompleted updates item with transcript path',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
        transcriptionService: mockTranscriptionService,
      ),
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'audio_1',
            title: 'Note.wav',
            type: DocumentType.audio,
            stageDescription: 'Transcribing audio...',
            isTranscribing: true,
          ),
        ],
      ),
      act: (bloc) => bloc.add(const AudioTranscriptionCompleted(
        itemId: 'audio_1',
        txtFilePath: '/tmp/transcript.txt',
        text: 'Sample transcribed text',
      )),
      expect: () => [
        predicate<UploadState>((s) =>
            !s.recentUploads.first.isTranscribing &&
            s.recentUploads.first.transcriptionFilePath ==
                '/tmp/transcript.txt' &&
            s.recentUploads.first.transcriptionText ==
                'Sample transcribed text'),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'AudioTranscriptionFailed marks isTranscribing false and sets error message',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
        transcriptionService: mockTranscriptionService,
      ),
      seed: () => const UploadState(
        recentUploads: [
          UploadItem(
            id: 'audio_1',
            title: 'Note.wav',
            type: DocumentType.audio,
            stageDescription: 'Transcribing audio...',
            isTranscribing: true,
          ),
        ],
      ),
      act: (bloc) => bloc.add(const AudioTranscriptionFailed(
        itemId: 'audio_1',
        error: 'Engine error',
      )),
      expect: () => [
        predicate<UploadState>((s) =>
            !s.recentUploads.first.isTranscribing &&
            s.status == UploadScreenStatus.failure &&
            s.errorMessage!.contains('Engine error')),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'StopAndSaveVoiceRecording emits failure when no audio path is captured',
      build: () {
        when(() => mockAudioService.stop()).thenAnswer((_) async => null);
        return UploadBloc(
          repository: mockRepository,
          audioRecordingService: mockAudioService,
          transcriptionService: mockTranscriptionService,
        );
      },
      seed: () => const UploadState(
        isRecordingCardVisible: true,
        isRecording: true,
        recordingDurationSeconds: 10,
      ),
      act: (bloc) => bloc.add(const StopAndSaveVoiceRecording()),
      expect: () => [
        const UploadState(
          isRecordingCardVisible: true,
          isRecording: false,
          recordingDurationSeconds: 10,
        ),
        predicate<UploadState>((s) =>
            !s.isRecordingCardVisible &&
            s.recentUploads.isEmpty &&
            s.status == UploadScreenStatus.failure &&
            s.errorMessage!.contains('No audio recording')),
      ],
    );

    blocTest<UploadBloc, UploadState>(
      'updates recording duration on UpdateRecordingDuration event',
      build: () => UploadBloc(
        repository: mockRepository,
        audioRecordingService: mockAudioService,
      ),
      act: (bloc) => bloc.add(const UpdateRecordingDuration(180)),
      expect: () => [
        const UploadState(recordingDurationSeconds: 180),
      ],
    );
  });
}
