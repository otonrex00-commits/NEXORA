import 'package:filmkit/filmkit.dart';
import 'package:material_ui/material_ui.dart';
import '../home/video_publish_tools_screen.dart';

/// Opens the on-device editor and returns the exported MP4 path.
/// Closing the editor returns null so the original is never uploaded by mistake.
Future<String?> editVideoForPublish(
  BuildContext context,
  String inputPath,
) async {
  final result = await FilmkitEditor.open(
    context,
    path: inputPath,
    title: 'Edit your video',
  );
  final exportedPath = result?.export?.path;
  if (exportedPath == null || !context.mounted) return null;
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => VideoPublishToolsScreen(inputPath: exportedPath),
    ),
  );
}
