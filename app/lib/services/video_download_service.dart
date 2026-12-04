import 'video_download_service_stub.dart'
    if (dart.library.io) 'video_download_service_io.dart' as platform;

Future<String?> saveVideoOffline({required String url, required String title}) =>
    platform.saveVideoOffline(url: url, title: title);

Future<void> removeDownloadedFile(String path) => platform.removeDownloadedFile(path);
Future<bool> downloadedFileExists(String path) => platform.downloadedFileExists(path);
Future<void> playDownloadedVideo(context, String path) => platform.playDownloadedVideo(context, path);
