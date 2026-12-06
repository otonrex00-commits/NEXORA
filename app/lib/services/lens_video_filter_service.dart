import 'package:cross_file/cross_file.dart';

import 'lens_video_filter_service_stub.dart'
    if (dart.library.io) 'lens_video_filter_service_native.dart' as platform;

Future<XFile> applyLensVideoFilter(
  XFile source, {
  required String filterName,
}) => platform.applyLensVideoFilter(source, filterName: filterName);
