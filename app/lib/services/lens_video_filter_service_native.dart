import 'dart:async';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:path_provider/path_provider.dart';

Future<XFile> applyLensVideoFilter(
  XFile source, {
  required String filterName,
}) async {
  final filter = _filterFor(filterName);
  if (filter == null) return source;

  final directory = await getTemporaryDirectory();
  final outputPath =
      '${directory.path}/nexora-lens-${DateTime.now().microsecondsSinceEpoch}.mp4';
  final hardwareEncoder = Platform.isAndroid
      ? 'h264_mediacodec'
      : Platform.isIOS
          ? 'h264_videotoolbox'
          : 'libopenh264';

  Future<String?> run(String encoder) async {
    final completed = Completer<String?>();
    final session = await FFmpegKit.executeWithArgumentsAsync(
      [
        '-y',
        '-i', source.path,
        '-map', '0:v:0',
        '-map', '0:a?',
        '-vf', filter,
        '-c:v', encoder,
        '-b:v', '4200k',
        '-maxrate', '4800k',
        '-bufsize', '8400k',
        '-c:a', 'aac',
        '-b:a', '128k',
        '-movflags', '+faststart',
        outputPath,
      ],
      (session) async {
        if (completed.isCompleted) return;
        final code = await session.getReturnCode();
        if (ReturnCode.isSuccess(code)) {
          completed.complete(null);
        } else {
          final output = await session.getOutput();
          if (!completed.isCompleted) {
            completed.complete(output ?? 'The camera filter could not be exported.');
          }
        }
      },
    );
    try {
      return await completed.future.timeout(const Duration(minutes: 10));
    } on TimeoutException {
      final sessionId = session.getSessionId();
      await FFmpegKit.cancel(sessionId);
      throw Exception('Lens filter export timed out. Try a shorter clip.');
    }
  }

  var failure = await run(hardwareEncoder);
  if (failure != null && hardwareEncoder != 'libopenh264') {
    final output = File(outputPath);
    if (await output.exists()) await output.delete();
    failure = await run('libopenh264');
  }
  if (failure != null) {
    final output = File(outputPath);
    if (await output.exists()) await output.delete();
    throw Exception('Could not apply the video filter: $failure');
  }

  final output = File(outputPath);
  if (!await output.exists() || await output.length() == 0) {
    throw Exception('The filtered video could not be saved.');
  }
  return XFile(outputPath, mimeType: 'video/mp4');
}

String? _filterFor(String name) => switch (name) {
  'Warm' => 'colorbalance=rs=0.08:gs=0.03:bs=-0.06,eq=saturation=1.08:contrast=1.04',
  'Cool' => 'colorbalance=rs=-0.06:gs=0.02:bs=0.10,eq=saturation=1.04',
  'Mono' => 'hue=s=0',
  'Fade' => 'eq=contrast=0.90:brightness=0.07:saturation=0.82',
  'Vivid' => 'eq=contrast=1.24:saturation=1.18:brightness=-0.03',
  'Rose' => 'colorbalance=rs=0.07:gs=-0.04:bs=0.02,eq=saturation=1.05',
  'Cinematic' => 'eq=contrast=1.12:saturation=0.90:brightness=-0.02,colorbalance=rs=0.04:bs=-0.04',
  'Amber' => 'colorbalance=rs=0.12:gs=0.03:bs=-0.10,eq=saturation=1.12',
  'Silver' => 'hue=s=0,eq=contrast=1.12:brightness=0.02',
  'Soft' => 'gblur=sigma=0.35,eq=saturation=0.95:brightness=0.02',
  'Night' => 'eq=brightness=-0.08:contrast=1.18:saturation=0.90',
  'Teal' => 'colorbalance=rs=-0.03:gs=0.04:bs=0.12,eq=saturation=1.10',
  _ => null,
};
