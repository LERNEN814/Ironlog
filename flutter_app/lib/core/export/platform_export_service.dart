import 'package:flutter/services.dart';

enum PlatformExportStatus { shared, unavailable, failed }

enum PlatformFileSaveStatus { saved, cancelled, unavailable, failed }

class PlatformFileSaveResult {
  const PlatformFileSaveResult({
    required this.status,
    this.fileName,
    this.errorMessage,
  });

  final PlatformFileSaveStatus status;
  final String? fileName;
  final String? errorMessage;
}

enum PlatformFilePickStatus { picked, cancelled, unavailable, failed }

class PlatformFilePickResult {
  const PlatformFilePickResult({
    required this.status,
    this.content,
    this.fileName,
    this.errorMessage,
  });

  final PlatformFilePickStatus status;
  final String? content;
  final String? fileName;
  final String? errorMessage;
}

class PlatformExportService {
  const PlatformExportService();

  static const _channel = MethodChannel('ironlog/export');

  Future<PlatformExportStatus> shareText({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('shareText', {
        'fileName': fileName,
        'content': content,
        'mimeType': mimeType,
      });
      return result == true
          ? PlatformExportStatus.shared
          : PlatformExportStatus.failed;
    } on MissingPluginException {
      return PlatformExportStatus.unavailable;
    } on PlatformException {
      return PlatformExportStatus.failed;
    } on Object {
      // A host without an initialized binary messenger must not block export
      // previews or the core offline logging flow.
      return PlatformExportStatus.unavailable;
    }
  }

  Future<PlatformFileSaveResult> saveTextFile({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'saveTextFile',
        {'fileName': fileName, 'content': content, 'mimeType': mimeType},
      );
      final status = raw?['status'] as String?;
      final savedName = raw?['fileName'] as String?;
      final error = raw?['error'] as String?;
      return switch (status) {
        'saved' => PlatformFileSaveResult(
          status: PlatformFileSaveStatus.saved,
          fileName: savedName != null && savedName.isNotEmpty ? savedName : null,
        ),
        'cancelled' => const PlatformFileSaveResult(
          status: PlatformFileSaveStatus.cancelled,
        ),
        'unavailable' => const PlatformFileSaveResult(
          status: PlatformFileSaveStatus.unavailable,
        ),
        _ => PlatformFileSaveResult(
          status: PlatformFileSaveStatus.failed,
          errorMessage: error,
        ),
      };
    } on MissingPluginException {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.unavailable,
      );
    } on PlatformException catch (e) {
      return PlatformFileSaveResult(
        status: PlatformFileSaveStatus.failed,
        errorMessage: e.message,
      );
    } on Object {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.unavailable,
      );
    }
  }

  Future<PlatformFileSaveResult> saveImageToGallery({
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'saveImageToGallery',
        {'bytes': bytes, 'fileName': fileName},
      );
      final status = raw?['status'] as String?;
      final savedName = raw?['fileName'] as String?;
      final error = raw?['error'] as String?;
      return switch (status) {
        'saved' => PlatformFileSaveResult(
          status: PlatformFileSaveStatus.saved,
          fileName: savedName != null && savedName.isNotEmpty
              ? savedName
              : null,
        ),
        'cancelled' => const PlatformFileSaveResult(
          status: PlatformFileSaveStatus.cancelled,
        ),
        'unavailable' => const PlatformFileSaveResult(
          status: PlatformFileSaveStatus.unavailable,
        ),
        _ => PlatformFileSaveResult(
          status: PlatformFileSaveStatus.failed,
          errorMessage: error,
        ),
      };
    } on MissingPluginException {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.unavailable,
      );
    } on PlatformException catch (e) {
      return PlatformFileSaveResult(
        status: PlatformFileSaveStatus.failed,
        errorMessage: e.message,
      );
    } on Object {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.unavailable,
      );
    }
  }

  Future<PlatformFilePickResult> pickTextFile({
    List<String> mimeTypes = const [
      'application/json',
      'text/plain',
      'application/octet-stream',
    ],
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'pickTextFile',
        {'mimeTypes': mimeTypes},
      );
      final status = raw?['status'] as String?;
      final content = raw?['content'] as String?;
      final pickedName = raw?['fileName'] as String?;
      final error = raw?['error'] as String?;
      return switch (status) {
        'picked' => PlatformFilePickResult(
          status: PlatformFilePickStatus.picked,
          content: content ?? '',
          fileName:
              pickedName != null && pickedName.isNotEmpty ? pickedName : null,
        ),
        'cancelled' => const PlatformFilePickResult(
          status: PlatformFilePickStatus.cancelled,
        ),
        'unavailable' => const PlatformFilePickResult(
          status: PlatformFilePickStatus.unavailable,
        ),
        _ => PlatformFilePickResult(
          status: PlatformFilePickStatus.failed,
          errorMessage: error,
        ),
      };
    } on MissingPluginException {
      return const PlatformFilePickResult(
        status: PlatformFilePickStatus.unavailable,
      );
    } on PlatformException catch (e) {
      return PlatformFilePickResult(
        status: PlatformFilePickStatus.failed,
        errorMessage: e.message,
      );
    } on Object {
      return const PlatformFilePickResult(
        status: PlatformFilePickStatus.unavailable,
      );
    }
  }
}
