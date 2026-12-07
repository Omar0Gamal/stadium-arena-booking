import 'dart:typed_data';

import 'package:arena_core/arena_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('ImageCodecService compresses oversized images to JPEG under Firestore limit',
      () async {
    final largeImage = img.Image(width: 1400, height: 1000);
    img.fill(largeImage, color: img.ColorRgb8(30, 100, 200));
    final rawPng = Uint8List.fromList(img.encodePng(largeImage));

    final encoded = await ImageCodecService.compressAndEncode(rawPng);
    final decodedBytes = ImageCodecService.decodeCached(encoded);

    expect(decodedBytes, isNotNull);
    expect(decodedBytes!.length, lessThanOrEqualTo(ArenaConstants.maxImageBytes));

    final decodedImg = img.decodeJpg(decodedBytes);
    expect(decodedImg, isNotNull);
    expect(decodedImg!.width, lessThanOrEqualTo(800));
  });
}
