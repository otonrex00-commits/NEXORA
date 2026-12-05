import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

/// Uploads a raw video body to a Mux Direct Upload URL and reports byte progress.
Future<void> uploadToMux({
  required Uri uploadUri,
  required XFile file,
  required int fileSize,
  void Function(int sent, int total)? onProgress,
}) async {
  if (fileSize <= 0) throw Exception('The selected video is empty.');

  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(minutes: 30),
    receiveTimeout: const Duration(minutes: 2),
    headers: const {'Content-Type': 'application/octet-stream'},
    validateStatus: (status) => status != null && status >= 200 && status < 300,
  ));

  try {
    if (kIsWeb) {
      // Safari and installed iPhone web apps need a byte buffer for XHR upload
      // progress. Keep the existing memory guard for mobile browsers.
      const browserLimit = 150 * 1024 * 1024;
      if (fileSize > browserLimit) {
        throw Exception('For browser and iPhone Home Screen uploads, choose a video up to 150 MB. Larger videos can be uploaded from the native app.');
      }
      final bytes = await file.readAsBytes();
      if (bytes.length != fileSize) {
        throw Exception('The selected video could not be read completely. Choose it again and retry.');
      }
      await dio.put<void>(
        uploadUri.toString(),
        data: bytes,
        options: Options(
          contentType: 'application/octet-stream',
          headers: {Headers.contentLengthHeader: fileSize},
        ),
        onSendProgress: onProgress,
      );
      return;
    }

    // Native apps stream the file to avoid loading large videos into memory.
    await dio.put<void>(
      uploadUri.toString(),
      data: file.openRead(),
      options: Options(
        contentType: 'application/octet-stream',
        headers: {Headers.contentLengthHeader: fileSize},
      ),
      onSendProgress: onProgress,
    );
  } on DioException catch (e) {
    final status = e.response?.statusCode;
    if (status != null) {
      throw Exception('Video upload was rejected (HTTP $status). Please retry.');
    }
    throw Exception(e.message ?? 'The video upload connection was interrupted. Check your connection and retry.');
  } finally {
    dio.close(force: true);
  }
}
