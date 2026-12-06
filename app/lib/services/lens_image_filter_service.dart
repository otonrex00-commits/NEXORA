import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

Future<XFile> applyLensImageFilter(
  XFile source, {
  required String filterName,
  required List<double> matrix,
}) async {
  if (matrix.length != 20) return source;
  final bytes = await source.readAsBytes();
  final output = await compute(_processLensImage, <Object>[bytes, matrix]);
  return XFile.fromData(
    output,
    name: 'nexora-lens-${filterName.toLowerCase()}.jpg',
    mimeType: 'image/jpeg',
  );
}

Uint8List _processLensImage(List<Object> arguments) {
  final bytes = arguments[0] as Uint8List;
  final matrix = (arguments[1] as List).cast<double>();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('This image format cannot be filtered. Choose a JPEG, PNG or WebP image.');
  }
  final image = img.bakeOrientation(decoded);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      final r = pixel.r.toDouble();
      final g = pixel.g.toDouble();
      final b = pixel.b.toDouble();
      final a = pixel.a.toDouble();
      final red = (matrix[0] * r + matrix[1] * g + matrix[2] * b + matrix[3] * a + matrix[4])
          .round().clamp(0, 255);
      final green = (matrix[5] * r + matrix[6] * g + matrix[7] * b + matrix[8] * a + matrix[9])
          .round().clamp(0, 255);
      final blue = (matrix[10] * r + matrix[11] * g + matrix[12] * b + matrix[13] * a + matrix[14])
          .round().clamp(0, 255);
      final alpha = (matrix[15] * r + matrix[16] * g + matrix[17] * b + matrix[18] * a + matrix[19])
          .round().clamp(0, 255);
      image.setPixelRgba(x, y, red, green, blue, alpha);
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 92));
}
