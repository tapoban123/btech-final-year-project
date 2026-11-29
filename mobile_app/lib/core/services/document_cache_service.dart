import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../network/dio_client.dart';

/// Progress callback reporting download ratio (0.0 - 1.0) and transferred byte counts.
typedef DownloadProgressCallback = void Function(
  double progress,
  int receivedBytes,
  int totalBytes,
);

/// Service responsible for downloading remote document assets (PDF, images, audio)
/// and caching them locally in the application's temporary cache directory
/// so subsequent preview requests load instantly without consuming permanent storage.
class DocumentCacheService {
  static final DocumentCacheService _instance =
      DocumentCacheService._internal();

  factory DocumentCacheService({
    Dio? dio,
    Future<Directory> Function()? directoryProvider,
  }) {
    if (dio != null || directoryProvider != null) {
      return DocumentCacheService._internal(
        dio: dio,
        directoryProvider: directoryProvider,
      );
    }
    return _instance;
  }

  final Dio _dio;
  final Future<Directory> Function() _directoryProvider;

  DocumentCacheService._internal({
    Dio? dio,
    Future<Directory> Function()? directoryProvider,
  })  : _dio = dio ?? DioClient().dio,
        _directoryProvider =
            directoryProvider ?? getTemporaryDirectory;

  /// Generates a deterministic cache file path for a given remote URL.
  Future<File> getTargetCacheFile(String url, {String? filename}) async {
    final baseDir = await _directoryProvider();
    final cacheDir =
        Directory('${baseDir.path}${Platform.pathSeparator}omni_document_cache');
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }

    final urlHash = url.hashCode.abs().toRadixString(16);
    final ext = (filename != null && filename.contains('.'))
        ? filename.substring(filename.lastIndexOf('.'))
        : (Uri.tryParse(url)?.path.contains('.') ?? false
            ? Uri.tryParse(url)!
                .path
                .substring(Uri.tryParse(url)!.path.lastIndexOf('.'))
            : '');

    final cleanName = filename != null
        ? filename.replaceAll(RegExp(r'[^\w\.\-]'), '_')
        : 'file$ext';

    final targetFilename = '${urlHash}_$cleanName';
    return File('${cacheDir.path}${Platform.pathSeparator}$targetFilename');
  }

  /// Checks if the URL has already been cached and is non-empty.
  Future<String?> getCachedFilePath(String url, {String? filename}) async {
    if (url.trim().isEmpty) return null;

    // Handle local paths or file:// schemes directly
    if (url.startsWith('file://')) {
      final localPath = Uri.parse(url).toFilePath();
      if (File(localPath).existsSync()) return localPath;
    }
    if (File(url).existsSync()) {
      return url;
    }

    try {
      // 1. Check direct match using sanitized target filename
      final targetFile = await getTargetCacheFile(url, filename: filename);
      if (targetFile.existsSync() && targetFile.lengthSync() > 0) {
        return targetFile.path;
      }

      // 2. Resilient fallback: search cache directory by URL hash prefix
      final baseDir = await _directoryProvider();
      final cacheDir =
          Directory('${baseDir.path}${Platform.pathSeparator}omni_document_cache');
      if (cacheDir.existsSync()) {
        final urlHash = url.hashCode.abs().toRadixString(16);
        final prefix = '${urlHash}_';
        final entities = cacheDir.listSync();
        for (final entity in entities) {
          if (entity is File) {
            final name = entity.uri.pathSegments.isNotEmpty
                ? entity.uri.pathSegments.last
                : entity.path.split(Platform.pathSeparator).last;
            if (name.startsWith(prefix) && entity.lengthSync() > 0) {
              return entity.path;
            }
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Downloads the remote document from [url] and writes it to disk.
  /// If already present in cache, returns the cached file path immediately.
  Future<String> downloadAndCache(
    String url, {
    String? filename,
    DownloadProgressCallback? onProgress,
  }) async {
    if (url.trim().isEmpty) {
      throw ArgumentError('Remote URL cannot be empty');
    }

    // Check if already in cache
    final existing = await getCachedFilePath(url, filename: filename);
    if (existing != null) {
      return existing;
    }

    final targetFile = await getTargetCacheFile(url, filename: filename);
    final tempFile = File('${targetFile.path}.tmp');

    try {
      await _dio.download(
        url,
        tempFile.path,
        onReceiveProgress: (received, total) {
          if (onProgress != null) {
            final progress =
                total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
            onProgress(progress, received, total);
          }
        },
      );

      if (tempFile.existsSync() && tempFile.lengthSync() > 0) {
        if (targetFile.existsSync()) {
          targetFile.deleteSync();
        }
        tempFile.renameSync(targetFile.path);
        return targetFile.path;
      } else {
        throw const HttpException('Downloaded file was empty');
      }
    } catch (e) {
      if (tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Clears the local document cache.
  Future<void> clearCache() async {
    try {
      final baseDir = await _directoryProvider();
      final cacheDir =
          Directory('${baseDir.path}${Platform.pathSeparator}omni_document_cache');
      if (cacheDir.existsSync()) {
        cacheDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  }
}
