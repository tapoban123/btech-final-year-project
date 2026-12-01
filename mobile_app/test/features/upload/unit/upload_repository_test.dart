import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/upload/api/upload_api_client.dart';
import 'package:mobile_app/features/upload/models/upload_response_model.dart';
import 'package:mobile_app/features/upload/repository/models/upload_item.dart';
import 'package:mobile_app/features/upload/repository/upload_repository.dart';

class MockUploadApiClient extends Mock implements UploadApiClient {}

void main() {
  late MockUploadApiClient mockApiClient;
  late UploadRepository repository;

  setUp(() {
    mockApiClient = MockUploadApiClient();
    repository = UploadRepository(apiClient: mockApiClient);
  });

  group('UploadRepository with Mock Responses', () {
    test('getRecentUploads maps DocumentUploadResponseModel to List<UploadItem>',
        () async {
      when(() => mockApiClient.getRecentUploads()).thenAnswer(
        (_) async => const [
          DocumentUploadResponseModel(
            documentId: 'u1',
            filename: 'Contract.pdf',
            contentType: 'application/pdf',
            message: 'Analyzing semantic vectors',
            status: 'processing',
          ),
          DocumentUploadResponseModel(
            documentId: 'u2',
            filename: 'Whiteboard.png',
            contentType: 'image/png',
            message: 'OCR complete',
            status: 'completed',
          ),
        ],
      );

      final uploads = await repository.getRecentUploads();

      expect(uploads.length, 2);
      expect(uploads.first.title, 'Contract.pdf');
      expect(uploads.first.type, DocumentType.pdf);
      expect(uploads.first.status, UploadProcessingStatus.processing);
      expect(uploads[1].type, DocumentType.image);
      expect(uploads[1].status, UploadProcessingStatus.completed);
      verify(() => mockApiClient.getRecentUploads()).called(1);
    });

    test('uploadFile sends file details and returns created UploadItem',
        () async {
      when(() => mockApiClient.uploadFile(
            'New_File.pdf',
            'pdf',
            filePath: any(named: 'filePath'),
          )).thenAnswer(
        (_) async => const DocumentUploadResponseModel(
          documentId: 'up_new',
          filename: 'New_File.pdf',
          contentType: 'application/pdf',
          message: 'Queued',
          status: 'processing',
        ),
      );

      final item =
          await repository.uploadFile('New_File.pdf', DocumentType.pdf);

      expect(item.id, 'up_new');
      expect(item.title, 'New_File.pdf');
      expect(item.type, DocumentType.pdf);
    });

    test('uploadBatch sends multiple files and maps DocumentUploadResponseModel list',
        () async {
      when(() => mockApiClient.uploadFiles(any())).thenAnswer(
        (_) async => const [
          DocumentUploadResponseModel(
            documentId: 'up_batch_1',
            filename: 'Doc1.pdf',
            contentType: 'application/pdf',
            message: 'Uploaded',
            status: 'completed',
          ),
          DocumentUploadResponseModel(
            documentId: 'up_batch_2',
            filename: 'Doc2.pdf',
            contentType: 'application/pdf',
            message: 'Uploaded',
            status: 'uploaded',
          ),
        ],
      );

      final items = await repository.uploadBatch([
        const UploadItem(
          id: 'temp_1',
          title: 'Doc1.pdf',
          type: DocumentType.pdf,
          stageDescription: 'Ready',
          filePath: '/path/doc1.pdf',
        ),
        const UploadItem(
          id: 'temp_2',
          title: 'Doc2.pdf',
          type: DocumentType.pdf,
          stageDescription: 'Ready',
          filePath: '/path/doc2.pdf',
        ),
      ]);

      expect(items.length, 2);
      expect(items[0].id, 'up_batch_1');
      expect(items[0].status, UploadProcessingStatus.completed);
      expect(items[1].id, 'up_batch_2');
      expect(items[1].status, UploadProcessingStatus.completed);
      verify(() => mockApiClient.uploadFiles(any())).called(1);
    });

    test('saveVoiceMemo sends duration and returns created memo UploadItem',
        () async {
      when(() => mockApiClient.saveVoiceMemo(120)).thenAnswer(
        (_) async => const VoiceMemoResponseModel(
          id: 'memo_123',
          title: 'Voice_Memo_123.m4a',
          type: 'audio',
          stageDescription: 'Transcribing audio vectors',
          status: 'processing',
        ),
      );

      final memo = await repository.saveVoiceMemo(120);

      expect(memo.id, 'memo_123');
      expect(memo.type, DocumentType.audio);
      verify(() => mockApiClient.saveVoiceMemo(120)).called(1);
    });

    test('uploadAudioFile sends audio + transcript and maps returned UploadItem',
        () async {
      when(() => mockApiClient.uploadAudioDocument(
            audioFilename: 'Memo.wav',
            audioFilePath: '/tmp/Memo.wav',
            transcriptionFilePath: '/tmp/Memo_transcript.txt',
            onSendProgress: any(named: 'onSendProgress'),
          )).thenAnswer(
        (_) async => const DocumentUploadResponseModel(
          documentId: 'audio_doc_1',
          filename: 'Memo.wav',
          contentType: 'audio/wav',
          sizeBytes: 2048,
          status: 'completed',
          message: 'Audio indexed',
          cloudinaryUrl: 'https://cdn.example.com/Memo.wav',
          transcriptionUrl: 'https://cdn.example.com/Memo_transcript.txt',
        ),
      );

      final item = await repository.uploadAudioFile(
        audioFilename: 'Memo.wav',
        audioFilePath: '/tmp/Memo.wav',
        transcriptionFilePath: '/tmp/Memo_transcript.txt',
        fileSize: 2048,
      );

      expect(item.id, 'audio_doc_1');
      expect(item.type, DocumentType.audio);
      expect(item.status, UploadProcessingStatus.completed);
      expect(item.filePath, '/tmp/Memo.wav');
      expect(item.transcriptionFilePath, '/tmp/Memo_transcript.txt');
    });

    test('uploadAudioFile throws when backend returns status failed', () async {
      when(() => mockApiClient.uploadAudioDocument(
            audioFilename: any(named: 'audioFilename'),
            audioFilePath: any(named: 'audioFilePath'),
            transcriptionFilePath: any(named: 'transcriptionFilePath'),
            onSendProgress: any(named: 'onSendProgress'),
          )).thenAnswer(
        (_) async => const DocumentUploadResponseModel(
          documentId: 'audio_fail_1',
          filename: 'Broken.wav',
          contentType: 'audio/wav',
          status: 'failed',
          message: 'Pinecone error',
        ),
      );

      expect(
        () => repository.uploadAudioFile(
          audioFilename: 'Broken.wav',
          audioFilePath: '/tmp/Broken.wav',
          transcriptionFilePath: '/tmp/Broken.txt',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('propagates exception when API fails', () async {
      when(() => mockApiClient.getRecentUploads())
          .thenThrow(Exception('Server Error 500'));

      expect(() => repository.getRecentUploads(), throwsA(isA<Exception>()));
    });
  });
}
