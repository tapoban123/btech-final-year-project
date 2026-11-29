import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/dashboard_metrics_model.dart';
import '../models/document_response_model.dart';
import '../models/document_search_model.dart';

/// API Client for dashboard document operations using global DioClient.
class DocumentApiClient {
  final Dio _dio;
  final Duration networkDelay;

  DocumentApiClient({
    Dio? dio,
    this.networkDelay = Duration.zero,
  }) : _dio = dio ?? DioClient().dio;

  Dio get client => _dio;

  Future<DocumentsResponseModel> getDocuments() async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    try {
      final response = await _dio.get(ApiConstants.documents);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map<String, dynamic>) {
          return DocumentsResponseModel.fromJson(data);
        } else if (data is List) {
          final list = data
              .map((e) =>
                  DocumentMetadataModel.fromJson(e as Map<String, dynamic>))
              .toList();
          return DocumentsResponseModel(documents: list);
        }
      }
      return const DocumentsResponseModel(documents: []);
    } catch (_) {
      // In offline or error conditions, return empty documents without dummy data
      return const DocumentsResponseModel(documents: []);
    }
  }

  Future<DashboardMetricsModel> getDashboardMetrics() async {
    if (networkDelay > Duration.zero) {
      await Future.delayed(networkDelay);
    }
    return const DashboardMetricsModel(
      synthesizedDocsCount: 0,
      audioNotesHours: 0.0,
      confidencePercentage: 0.0,
    );
  }

  Future<DocumentSearchResponseModel> searchDocuments(
    DocumentSearchRequestModel request,
  ) async {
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
    } catch (_) {
      return DocumentSearchResponseModel(
        query: request.query,
        documents: [],
      );
    }
    return DocumentSearchResponseModel(
      query: request.query,
      documents: [],
    );
  }
}
