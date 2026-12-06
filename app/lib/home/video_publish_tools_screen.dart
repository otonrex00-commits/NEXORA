import 'dart:async';
import 'nexora_keyboard.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:filmkit/filmkit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

class VideoPublishToolsScreen extends StatefulWidget {
  const VideoPublishToolsScreen({super.key, required this.inputPath});
  final String inputPath;

  @override
  State<VideoPublishToolsScreen> createState() => _VideoPublishToolsScreenState();
}

class _VideoPublishToolsScreenState extends State<VideoPublishToolsScreen> {
  final _overlayController = TextEditingController();
  VideoPlayerController? _preview;
  final AudioPlayer _musicPreview = AudioPlayer();
  String? _musicPath;
  String? _musicName;
  String? _error;
  Duration _duration = Duration.zero;
  bool _hasOriginalAudio = true;
  bool _fadeIn = false;
  bool _fadeOut = false;
  bool _loading = true;
  bool _exporting = false;
  double _originalVolume = 1;
  double _musicVolume = 0.65;
  double _overlayFontSize = 42;
  String _overlayPosition = 'bottom';
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    try {
      final info = await Filmkit.getVideoInfo(widget.inputPath);
      final controller = VideoPlayerController.file(File(widget.inputPath));
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_originalVolume);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _duration = info.duration;
        _hasOriginalAudio = info.hasAudio;
        _preview = controller;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Video preview could not be opened: $e';
        });
      }
    }
  }

  Future<void> _pickMusic() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final path = file.path;
      if (path == null || path.isEmpty) {
        throw Exception('This audio file could not be opened from the selected location.');
      }
      await _musicPreview.setLoopMode(LoopMode.one);
      await _musicPreview.setVolume(_musicVolume);
      await _musicPreview.setFilePath(path);
      final currentPosition = _preview?.value.position ?? Duration.zero;
      await _musicPreview.seek(currentPosition);
      if (_preview?.value.isPlaying == true) unawaited(_musicPreview.play());
      if (mounted) {
        setState(() {
          _musicPath = path;
          _musicName = file.name;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not add soundtrack: $e');
    }
  }

  String _escapeDrawText(String value) => value
      .replaceAll('\\\\', '\\\\\\\\')
      .replaceAll(':', '\\\\:')
      .replaceAll("'", "\\\\'")
      .replaceAll('%', '\\\\%')
      .replaceAll(',', '\\\\,')
      .replaceAll('[', '\\\\[')
      .replaceAll(']', '\\\\]');

  List<String> _audioFadeFilters() {
    final filters = <String>[];
    if (_fadeIn) {
      filters.add('afade=t=in:st=0:d=0.45');
    }
    if (_fadeOut && _duration.inMilliseconds > 500) {
      final start = (_duration.inMilliseconds / 1000 - 0.45).toStringAsFixed(3);
      filters.add('afade=t=out:st=$start:d=0.45');
    }
    return filters;
  }

  Future<void> _export() async {
    if (_exporting || _loading) return;
    await _preview?.pause();
    await _musicPreview.pause();
    if (!mounted) return;
    final overlay = _overlayController.text.trim().replaceAll('\n', ' ');
    final hasChanges = _musicPath != null ||
        overlay.isNotEmpty ||
        _fadeIn ||
        _fadeOut ||
        (_hasOriginalAudio && _originalVolume < 0.995);
    if (!hasChanges) {
      Navigator.of(context).pop(widget.inputPath);
      return;
    }

    setState(() {
      _exporting = true;
      _progress = 0;
      _error = null;
    });

    try {
      final directory = await getTemporaryDirectory();
      final outputPath =
          '${directory.path}/nexora-publish-${DateTime.now().microsecondsSinceEpoch}.mp4';
      final args = <String>['-hide_banner', '-y', '-i', widget.inputPath];
      if (_musicPath != null) {
        args.addAll(['-stream_loop', '-1', '-i', _musicPath!]);
      }

      final videoFilters = <String>[];
      if (_fadeIn) videoFilters.add('fade=t=in:st=0:d=0.45');
      if (_fadeOut && _duration.inMilliseconds > 500) {
        final start = (_duration.inMilliseconds / 1000 - 0.45).toStringAsFixed(3);
        videoFilters.add('fade=t=out:st=$start:d=0.45');
      }
      if (overlay.isNotEmpty) {
        final overlayY = switch (_overlayPosition) {
          'top' => 'y=72',
          'center' => 'y=(h-text_h)/2',
          _ => 'y=h-text_h-88',
        };
        videoFilters.add(
          "drawtext=font='Sans':text='${_escapeDrawText(overlay)}':"
          'fontcolor=white:fontsize=${_overlayFontSize.round()}:box=1:boxcolor=black@0.48:'
          'boxborderw=18:x=(w-text_w)/2:$overlayY',
        );
      }
      if (videoFilters.isNotEmpty) {
        args.addAll(['-vf', videoFilters.join(',')]);
        args.addAll([
          '-c:v',
          Platform.isIOS ? 'h264_videotoolbox' : 'h264_mediacodec',
          '-b:v',
          '6M',
          '-pix_fmt',
          'yuv420p',
        ]);
      } else {
        args.addAll(['-c:v', 'copy']);
      }

      final audioFadeFilters = _audioFadeFilters();
      final audioFadeSuffix = audioFadeFilters.isEmpty ? '' : ',${audioFadeFilters.join(',')}';
      if (_musicPath != null) {
        final musicGain = _musicVolume.toStringAsFixed(2);
        if (_hasOriginalAudio) {
          final originalGain = _originalVolume.toStringAsFixed(2);
          args.addAll([
            '-filter_complex',
            '[0:a:0]volume=$originalGain[original];'
                '[1:a:0]volume=$musicGain[music];'
                '[original][music]amix=inputs=2:duration=longest:dropout_transition=2$audioFadeSuffix[aout]',
            '-map',
            '0:v:0',
            '-map',
            '[aout]',
          ]);
        } else {
          args.addAll([
            '-filter_complex',
            '[1:a:0]volume=$musicGain$audioFadeSuffix[aout]',
            '-map',
            '0:v:0',
            '-map',
            '[aout]',
          ]);
        }
        args.addAll(['-c:a', 'aac', '-b:a', '160k', '-shortest']);
      } else if (_hasOriginalAudio) {
        final audioFilters = <String>[];
        if (_originalVolume < 0.995) {
          audioFilters.add('volume=${_originalVolume.toStringAsFixed(2)}');
        }
        if (_fadeIn) {
          audioFilters.add('afade=t=in:st=0:d=0.45');
        }
        if (_fadeOut && _duration.inMilliseconds > 500) {
          final start = (_duration.inMilliseconds / 1000 - 0.45).toStringAsFixed(3);
          audioFilters.add('afade=t=out:st=$start:d=0.45');
        }
        args.addAll(['-map', '0:v:0', '-map', '0:a:0']);
        if (audioFilters.isNotEmpty) args.addAll(['-af', audioFilters.join(',')]);
        args.addAll(['-c:a', 'aac', '-b:a', '160k']);
      } else {
        args.addAll(['-map', '0:v:0', '-an']);
      }

      FFmpegKitConfig.setFontDirectoryList([
        '/system/fonts',
        '/System/Library/Fonts',
      ]);
      args.addAll(['-movflags', '+faststart', outputPath]);

      Future<String> runExport(List<String> command) async {
        final completed = Completer<String>();
        await FFmpegKit.executeWithArgumentsAsync(
          command,
          (session) async {
            final returnCode = await session.getReturnCode();
            if (ReturnCode.isSuccess(returnCode)) {
              if (!completed.isCompleted) completed.complete(outputPath);
            } else {
              final output = (await session.getOutput()) ?? '';
              final details = output.length > 1200
                  ? output.substring(output.length - 1200)
                  : output;
              if (!completed.isCompleted) {
                completed.completeError(Exception(
                  details.isEmpty ? 'Video export failed. Try a shorter video.' : details,
                ));
              }
            }
          },
          null,
          (statistics) {
            if (!mounted || _duration.inMilliseconds <= 0) return;
            final next = (statistics.getTime() / _duration.inMilliseconds)
                .clamp(0.0, 1.0)
                .toDouble();
            setState(() => _progress = next);
          },
        );
        return completed.future;
      }

      String exportedPath;
      try {
        exportedPath = await runExport(args);
      } catch (_) {
        final hardwareCodec = Platform.isIOS ? 'h264_videotoolbox' : 'h264_mediacodec';
        final codecIndex = args.indexOf(hardwareCodec);
        if (codecIndex < 0) rethrow;
        final fallbackArgs = List<String>.from(args);
        fallbackArgs[codecIndex] = 'libopenh264';
        if (mounted) setState(() => _error = 'Using compatibility encoder for this device…');
        exportedPath = await runExport(fallbackArgs);
      }
      if (!mounted) return;
      setState(() => _progress = 1);
      Navigator.of(context).pop(exportedPath);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not finish editing: $e';
          _exporting = false;
        });
      }
    }
  }

  String _durationLabel(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _overlayController.dispose();
    _preview?.dispose();
    unawaited(_musicPreview.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Final touches'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _exporting ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (preview != null && preview.value.isInitialized)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: AspectRatio(
                        aspectRatio: preview.value.aspectRatio,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoPlayer(preview),
                              if (_overlayController.text.trim().isNotEmpty)
                                Align(
                                  alignment: switch (_overlayPosition) {
                                    'top' => Alignment.topCenter,
                                    'center' => Alignment.center,
                                    _ => Alignment.bottomCenter,
                                  },
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      12,
                                      _overlayPosition == 'top' ? 24 : 12,
                                      12,
                                      _overlayPosition == 'bottom' ? 28 : 12,
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                        child: Text(
                                          _overlayController.text.trim(),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: (_overlayFontSize / 2.5).clamp(10, 30).toDouble(),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Center(
                                child: IconButton.filled(
                                  tooltip: preview.value.isPlaying ? 'Pause preview' : 'Play preview',
                                  onPressed: () {
                                    if (preview.value.isPlaying) {
                                      preview.pause();
                                      _musicPreview.pause();
                                    } else {
                                      preview.play();
                                      if (_musicPath != null) {
                                        _musicPreview.seek(preview.value.position);
                                        _musicPreview.play();
                                      }
                                    }
                                    setState(() {});
                                  },
                                  icon: Icon(preview.value.isPlaying ? Icons.pause : Icons.play_arrow),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Preview · ${_durationLabel(_duration)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 22),
                Text('Soundtrack', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.music_note),
                    title: Text(_musicName ?? 'Add music or a sound effect'),
                    subtitle: Text(_musicPath == null
                        ? 'Choose an audio file stored on your device'
                        : 'The track will be mixed into the exported video'),
                    trailing: _musicPath == null
                        ? const Icon(Icons.add_circle_outline)
                        : IconButton(
                            tooltip: 'Remove soundtrack',
                            onPressed: _exporting
                                ? null
                                : () {
                                    unawaited(_musicPreview.stop());
                                    setState(() {
                                      _musicPath = null;
                                      _musicName = null;
                                    });
                                  },
                            icon: const Icon(Icons.close),
                          ),
                    onTap: _exporting ? null : _pickMusic,
                  ),
                ),
                if (_musicPath != null) ...[
                  const SizedBox(height: 10),
                  Text('Music volume · ${(_musicVolume * 100).round()}%'),
                  Slider(
                    value: _musicVolume,
                    onChanged: _exporting
                        ? null
                        : (value) {
                            setState(() => _musicVolume = value);
                            unawaited(_musicPreview.setVolume(value));
                          },
                  ),
                ],
                if (_hasOriginalAudio) ...[
                  const SizedBox(height: 12),
                  Text('Original video sound · ${(_originalVolume * 100).round()}%'),
                  Slider(
                    value: _originalVolume,
                    onChanged: _exporting
                        ? null
                        : (value) {
                            setState(() => _originalVolume = value);
                            unawaited(_preview?.setVolume(value) ?? Future<void>.value());
                          },
                  ),
                ],
                const SizedBox(height: 14),
                Text('Text overlay', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                NexoraInputField(
                  controller: _overlayController,
                  maxLength: 90,
                  minLines: 1,
                  maxLines: 2,
                  enabled: !_exporting,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Add a title or caption on your video',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_overlayController.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _overlayPosition,
                    decoration: const InputDecoration(
                      labelText: 'Text position',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'top', child: Text('Top')),
                      DropdownMenuItem(value: 'center', child: Text('Center')),
                      DropdownMenuItem(value: 'bottom', child: Text('Bottom')),
                    ],
                    onChanged: _exporting
                        ? null
                        : (value) {
                            if (value != null) setState(() => _overlayPosition = value);
                          },
                  ),
                  const SizedBox(height: 8),
                  Text('Text size · ${_overlayFontSize.round()}'),
                  Slider(
                    min: 24,
                    max: 72,
                    divisions: 8,
                    value: _overlayFontSize,
                    onChanged: _exporting
                        ? null
                        : (value) => setState(() => _overlayFontSize = value),
                  ),
                ],
                const SizedBox(height: 8),
                Text('Transitions', style: Theme.of(context).textTheme.titleMedium),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fade in'),
                  subtitle: const Text('Start the video with a smooth fade'),
                  value: _fadeIn,
                  onChanged: _exporting ? null : (value) => setState(() => _fadeIn = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fade out'),
                  subtitle: const Text('End the video with a smooth fade'),
                  value: _fadeOut,
                  onChanged: _exporting ? null : (value) => setState(() => _fadeOut = value),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ],
                if (_exporting) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _progress == 0 ? null : _progress),
                  const SizedBox(height: 6),
                  Text('Rendering video · ${(_progress * 100).round()}%'),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _exporting || _loading ? null : _export,
                  icon: _exporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(_exporting ? 'Preparing video…' : 'Use edited video'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Editing happens on this device. Your original video is kept unchanged.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
