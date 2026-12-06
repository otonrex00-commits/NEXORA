import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'dart:async';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

Future<String?> saveVideoOffline({required String url, required String title}) async {
  final directory = await getApplicationDocumentsDirectory();
  final folder = Directory('${directory.path}/nexora_downloads');
  if (!await folder.exists()) await folder.create(recursive: true);
  final safe = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-

Future<void> removeDownloadedFile(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}

Future<bool> downloadedFileExists(String path) => File(path).exists();

Future<void> playDownloadedVideo(BuildContext context, String path) async {
  final controller = VideoPlayerController.file(File(path));
  await controller.initialize();
  if (!context.mounted) { await controller.dispose(); return; }
  await showDialog<void>(context: context, builder: (ctx) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: SafeArea(child: Stack(children: [
      Center(child: AspectRatio(aspectRatio: controller.value.aspectRatio, child: VideoPlayer(controller))),
      Positioned(top: 8, right: 8, child: IconButton(
        color: Colors.white, onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close),
      )),
      Positioned(bottom: 18, left: 18, right: 18, child: VideoProgressIndicator(controller, allowScrubbing: true)),
      Positioned(bottom: 36, left: 0, right: 0, child: Center(child: IconButton(
        color: Colors.white, iconSize: 42,
        icon: Icon(controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
        onPressed: () { controller.value.isPlaying ? controller.pause() : controller.play(); },
      ))),
    ])),
  ));
  await controller.dispose();
}
), '');
  final path = '${folder.path}/${DateTime.now().microsecondsSinceEpoch}-${safe.isEmpty ? 'video' : safe}.mp4';
  final file = File(path);
  final completed = Completer<String?>();
  await FFmpegKit.executeWithArgumentsAsync(
    [
      '-y',
      '-i', url,
      '-map', '0:v:0',
      '-map', '0:a:0?',
      '-c', 'copy',
      '-movflags', '+faststart',
      path,
    ],
    (session) async {
      if (completed.isCompleted) return;
      final returnCode = await session.getReturnCode();
      if (completed.isCompleted) return;
      if (ReturnCode.isSuccess(returnCode)) {
        completed.complete(null);
      } else {
        final output = await session.getOutput();
        if (!completed.isCompleted) {
          completed.complete(output ?? 'The HLS stream could not be saved.');
        }
      }
    },
  );
  String? failure;
  try {
    failure = await completed.future.timeout(const Duration(minutes: 45));
  } on TimeoutException {
    final sessionId = await session.getSessionId();
    if (sessionId != null) await FFmpegKit.cancel(sessionId);
    if (await file.exists()) await file.delete();
    throw Exception('Offline download timed out. Try again on a stronger connection.');
  }
  if (failure != null) {
    if (await file.exists()) await file.delete();
    throw Exception('Offline download failed: $failure');
  }
  if (!await file.exists() || await file.length() == 0 || await file.length() > 512 * 1024 * 1024) {
    if (await file.exists()) await file.delete();
    throw Exception('The downloaded video is empty or exceeds the 512 MB offline limit.');
  }
  return file.path;
}

Future<void> removeDownloadedFile(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}

Future<bool> downloadedFileExists(String path) => File(path).exists();

Future<void> playDownloadedVideo(BuildContext context, String path) async {
  final controller = VideoPlayerController.file(File(path));
  await controller.initialize();
  if (!context.mounted) { await controller.dispose(); return; }
  await showDialog<void>(context: context, builder: (ctx) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: SafeArea(child: Stack(children: [
      Center(child: AspectRatio(aspectRatio: controller.value.aspectRatio, child: VideoPlayer(controller))),
      Positioned(top: 8, right: 8, child: IconButton(
        color: Colors.white, onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close),
      )),
      Positioned(bottom: 18, left: 18, right: 18, child: VideoProgressIndicator(controller, allowScrubbing: true)),
      Positioned(bottom: 36, left: 0, right: 0, child: Center(child: IconButton(
        color: Colors.white, iconSize: 42,
        icon: Icon(controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
        onPressed: () { controller.value.isPlaying ? controller.pause() : controller.play(); },
      ))),
    ])),
  ));
  await controller.dispose();
}
