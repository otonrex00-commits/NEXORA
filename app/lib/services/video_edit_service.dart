import 'package:material_ui/material_ui.dart';

import 'video_edit_service_stub.dart'
    if (dart.library.io) 'video_edit_service_native.dart' as implementation;

/// Cross-platform entry point. Native iOS/Android use the local editor;
/// web uses the original file until the browser editor is implemented.
Future<String?> editVideoForPublish(
  BuildContext context,
  String inputPath,
) => implementation.editVideoForPublish(context, inputPath);
