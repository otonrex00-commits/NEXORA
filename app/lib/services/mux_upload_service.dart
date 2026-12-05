import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Uploads to a Mux Direct Upload URL without relying on streamed request
/// bodies in browser/PWA environments (which use XMLHttpRequest).
Future<void> uploadToMux({
  required Uri uploadUri,
  required XFile file,
  required int fileSize,
}) async {
  if (fileSize <= 0) throw Exception('The selected video is empty.');
  if (kIsWeb) {
    // Safari/iOS home-screen apps use the web implementation. Keep the
    // in-memory upload limit conservative to avoid exhausting device memory.
    const browserLimit = 150 * 1024 * 1024;
    if (fileSize > browserLimit) {
      throw Exception('For browser and iPhone home-screen uploads, choose a video up to 150 MB. Larger videos can be uploaded from the native app.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length != fileSize) {
      throw Exception('The selected video could not be read completely. Choose it again and retry.');
    }
    final response = await http.put(
      uploadUri,
      headers: const {'Content-Type': 'application/octet-stream'},
      body: bytes,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Video upload was rejected (HTTP ${response.statusCode}). Please retry.');
    }
    return;
  }

  final request = http.StreamedRequest('PUT', uploadUri);
  request.contentLength = fileSize;
  request.headers['Content-Type'] = 'application/octet-stream';
  final client = http.Client();
  try {
    final uploadFuture = client.send(request);
    await request.sink.addStream(file.openRead());
    await request.sink.close();
    final response = await uploadFuture;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Video upload was rejected (HTTP ${response.statusCode}). Please retry.');
    }
  } finally {
    client.close();
  }
}
