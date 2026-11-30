import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/search_model.dart';

/// Dedicated API Client for semantic search operations (/api/v1/documents/search).
class SearchApiClient {
  final Dio _dio;
  final Duration networkDelay;

  SearchApiClient({
    Dio? dio,
    this.networkDelay = Duration.zero,
  }) : _dio = dio ?? DioClient().dio;

  Dio get client => _dio;

  Future<DocumentSearchResponseModel> searchDocuments(
    DocumentSearchRequestModel request, {
    bool throwOnError = false,
  }) async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    try {
      final response = await _dio.post(
        ApiConstants.searchDocuments,
        data: request.toJson(),
      );
      if (response.statusCode == 200 && response.data != null) {
        return DocumentSearchResponseModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      if (throwOnError) {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Search service returned status ${response.statusCode}',
        );
      }
    } catch (e) {
      if (throwOnError) {
        rethrow;
      }
      return DocumentSearchResponseModel(
        query: request.query,
        documents: const [],
      );
    }
    return DocumentSearchResponseModel(
      query: request.query,
      documents: const [],
    );
  }
}
