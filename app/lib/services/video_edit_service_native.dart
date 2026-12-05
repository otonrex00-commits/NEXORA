import 'package:filmkit/filmkit.dart';
import 'package:material_ui/material_ui.dart';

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
  return result?.export?.path;
}
