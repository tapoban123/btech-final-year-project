import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/chat_history_model.dart';
import '../models/chat_query_model.dart';

/// API Client for RAG Chat & Multimodal Assistant operations using global DioClient.
class ChatApiClient {
  final Dio _dio;
  final Duration networkDelay;

  ChatApiClient({
    Dio? dio,
    this.networkDelay = Duration.zero,
  }) : _dio = dio ?? DioClient().dio;

  Dio get client => _dio;

  Future<List<ChatHistoryItemModel>> getInitialChatHistory() async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    return const [];
  }

  Future<List<ActiveRAGContextModel>> getActiveContexts() async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    return const [];
  }

  Future<MultiDocumentQueryResponseModel> sendQuery(
    DocumentQueryRequestModel request,
  ) async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }

    final response = await _dio.post(
      ApiConstants.queryDocuments,
      data: request.toJson(),
    );

    if (response.statusCode == 200 && response.data != null) {
      return MultiDocumentQueryResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    }

    throw DioException(
      requestOptions: response.requestOptions,
      response: response,
      type: DioExceptionType.badResponse,
      error: 'Chat service returned status ${response.statusCode}',
    );
  }
}
