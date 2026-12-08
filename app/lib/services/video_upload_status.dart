import 'package:flutter/foundation.dart';

/// App-wide upload status shared by Shorts and long-video publishing screens.
final ValueNotifier<Map<String, dynamic>?> nexoraActiveVideoUpload = ValueNotifier(null);
