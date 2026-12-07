import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../constants/arena_constants.dart';
import '../exceptions/booking_exceptions.dart';

class ImageCodecService {
  ImageCodecService._();

  static const int _maxCacheEntries = 64;
  static final Map<int, Uint8List> _decodeCache = <int, Uint8List>{};

  static Future<String> compressAndEncode(Uint8List rawBytes) async {
    final compressed = await compute(_compressInIsolate, rawBytes);

    if (compressed.length > ArenaConstants.maxImageBytes) {
      throw ImageTooLargeException(
        actualBytes: compressed.length,
        maxBytes: ArenaConstants.maxImageBytes,
      );
    }

    return base64Encode(compressed);
  }

  static Uint8List _compressInIsolate(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return rawBytes;
    }

    var current = decoded;
    if (current.width > 800 || current.height > 600) {
      current = img.copyResize(
        current,
        width: current.width >= current.height ? 800 : null,
        height: current.height > current.width ? 600 : null,
        maintainAspect: true,
      );
    }

    var jpeg = Uint8List.fromList(img.encodeJpg(current, quality: 68));
    if (jpeg.length > ArenaConstants.maxImageBytes) {
      final smaller = img.copyResize(
        current,
        width: (current.width * 0.75).round().clamp(1, 640),
        maintainAspect: true,
      );
      jpeg = Uint8List.fromList(img.encodeJpg(smaller, quality: 48));
    }

    return jpeg;
  }

  static Uint8List? decodeCached(String base64String) {
    if (base64String.isEmpty) return null;
    final key = base64String.hashCode;
    final cached = _decodeCache[key];
    if (cached != null) return cached;

    try {
      final decoded = base64Decode(base64String);
      if (_decodeCache.length >= _maxCacheEntries) {
        _decodeCache.remove(_decodeCache.keys.first);
      }
      _decodeCache[key] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }
}
