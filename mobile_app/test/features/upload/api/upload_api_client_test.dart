import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/upload/api/upload_api_client.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late UploadApiClient apiClient;

  setUp(() {
    mockDio = MockDio();
    apiClient = UploadApiClient(dio: mockDio);
  });

  group('UploadApiClient uploadFile Tests', () {
    test('returns local processing model when filePath is not provided',
        () async {
      final result = await apiClient.uploadFile('Virtual_Doc.pdf', 'pdf');

      expect(result.filename, 'Virtual_Doc.pdf');
      expect(result.contentType, 'pdf');
      expect(result.status, 'processing');
      verifyZeroInteractions(mockDio);
    });

    test('posts FormData and returns DocumentUploadResponseModel on HTTP 201',
        () async {
      when(() => mockDio.post(
            ApiConstants.uploadDocuments,
            data: any(named: 'data'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.uploadDocuments),
          statusCode: 201,
          data: {
            'total_files': 1,
            'successful': 1,
            'failed': 0,
            'results': [
              {
                'document_id': 'doc_uploaded_1',
                'filename': 'Test_Uploaded.pdf',
                'content_type': 'application/pdf',
                'size_bytes': 2048,
                'status': 'completed',
                'message': 'Indexed successfully',
              },
            ],
          },
        ),
      );

      // Create a dummy memory file or test path
      final result = await apiClient.uploadFile(
        'Test_Uploaded.pdf',
        'application/pdf',
        filePath: 'test/core/network/dio_client_test.dart', // valid existing file
      );

      expect(result.documentId, 'doc_uploaded_1');
      expect(result.filename, 'Test_Uploaded.pdf');
      expect(result.status, 'completed');
      expect(result.message, 'Indexed successfully');
      verify(() => mockDio.post(
            ApiConstants.uploadDocuments,
            data: any(named: 'data'),
          )).called(1);
    });

    test('uploadFiles posts multiple files in single FormData batch and returns results',
        () async {
      when(() => mockDio.post(
            ApiConstants.uploadDocuments,
            data: any(named: 'data'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.uploadDocuments),
          statusCode: 201,
          data: {
            'total_files': 2,
            'successful': 2,
            'failed': 0,
            'results': [
              {
                'document_id': 'doc_batch_1',
                'filename': 'Batch1.pdf',
                'content_type': 'application/pdf',
                'size_bytes': 1024,
                'status': 'completed',
                'message': 'Indexed successfully',
              },
              {
                'document_id': 'doc_batch_2',
                'filename': 'Batch2.pdf',
                'content_type': 'application/pdf',
                'size_bytes': 2048,
                'status': 'completed',
                'message': 'Indexed successfully',
              },
            ],
          },
        ),
      );

      final results = await apiClient.uploadFiles([
        (
          filename: 'Batch1.pdf',
          filePath: 'test/core/network/dio_client_test.dart',
          fileType: 'application/pdf',
        ),
        (
          filename: 'Batch2.pdf',
          filePath: 'test/core/network/dio_client_test.dart',
          fileType: 'application/pdf',
        ),
      ]);

      expect(results.length, 2);
      expect(results[0].documentId, 'doc_batch_1');
      expect(results[0].filename, 'Batch1.pdf');
      expect(results[1].documentId, 'doc_batch_2');
      expect(results[1].filename, 'Batch2.pdf');

      verify(() => mockDio.post(
            ApiConstants.uploadDocuments,
            data: any(named: 'data'),
          )).called(1);
    });

    test('rethrows DioException when file upload fails', () async {
      when(() => mockDio.post(
            ApiConstants.uploadDocuments,
            data: any(named: 'data'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.uploadDocuments),
          type: DioExceptionType.badResponse,
        ),
      );

      expect(
        () => apiClient.uploadFile(
          'Failed_Upload.pdf',
          'application/pdf',
          filePath: 'test/core/network/dio_client_test.dart',
        ),
        throwsA(isA<DioException>()),
      );
    });

    test(
        'uploadAudioDocument posts audio_file and transcription_file to /documents/upload/audio',
        () async {
      when(() => mockDio.post(
            ApiConstants.uploadAudioDocument,
            data: any(named: 'data'),
            onSendProgress: any(named: 'onSendProgress'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.uploadAudioDocument),
          statusCode: 201,
          data: {
            'id': 'audio_uuid_1',
            'document_id': 'audio_uuid_1',
            'filename': 'Voice_Memo.wav',
            'content_type': 'audio/wav',
            'size_bytes': 4096,
            'status': 'completed',
            'message': 'Audio document and transcription indexed successfully',
            'cloudinary_public_id': 'audio_uuid_1_audio',
            'cloudinary_url': 'https://res.cloudinary.com/test/video/upload/audio_uuid_1_audio.wav',
            'transcription_public_id': 'audio_uuid_1_transcript',
            'transcription_url': 'https://res.cloudinary.com/test/raw/upload/audio_uuid_1_transcript.txt',
          },
        ),
      );

      final result = await apiClient.uploadAudioDocument(
        audioFilename: 'Voice_Memo.wav',
        audioFilePath: 'test/core/network/dio_client_test.dart',
        transcriptionFilePath: 'test/core/utils/app_formatters_test.dart',
      );

      expect(result.resolvedId, 'audio_uuid_1');
      expect(result.filename, 'Voice_Memo.wav');
      expect(result.status, 'completed');
      expect(result.cloudinaryUrl,
          'https://res.cloudinary.com/test/video/upload/audio_uuid_1_audio.wav');
      expect(result.transcriptionUrl,
          'https://res.cloudinary.com/test/raw/upload/audio_uuid_1_transcript.txt');

      final captured = verify(() => mockDio.post(
            ApiConstants.uploadAudioDocument,
            data: captureAny(named: 'data'),
            onSendProgress: any(named: 'onSendProgress'),
          )).captured;
      final formData = captured.first as FormData;
      final fieldNames = formData.files.map((e) => e.key).toList();
      expect(fieldNames, containsAll(['audio_file', 'transcription_file']));
    });
  });

  group('UploadApiClient VoiceMemo and RecentUploads Tests', () {
    test('saveVoiceMemo returns VoiceMemoResponseModel', () async {
      final memo = await apiClient.saveVoiceMemo(180);

      expect(memo.id, startsWith('memo_'));
      expect(memo.type, 'audio');
      expect(memo.stageDescription, 'Transcribing audio vectors');
      expect(memo.status, 'processing');
    });

    test('getRecentUploads returns empty list', () async {
      final uploads = await apiClient.getRecentUploads();
      expect(uploads, isEmpty);
    });
  });
}
