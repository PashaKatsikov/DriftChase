import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Decodes and caches [ui.Image] instances so the game loop can draw them
/// synchronously on every frame.
class GameAssets {
  GameAssets._();
  static final GameAssets instance = GameAssets._();

  final Map<String, ui.Image> _images = {};
  bool _loaded = false;
  bool get loaded => _loaded;

  ui.Image image(String path) {
    final img = _images[path];
    if (img == null) {
      throw StateError('Image not loaded: $path');
    }
    return img;
  }

  ui.Image? maybe(String path) => _images[path];

  Future<void> load(List<String> paths) async {
    for (final path in paths) {
      if (_images.containsKey(path)) continue;
      final ByteData data = await rootBundle.load(path);
      final Uint8List bytes = data.buffer.asUint8List();
      final ui.Codec codec = await ui.instantiateImageCodec(bytes);
      final ui.FrameInfo frame = await codec.getNextFrame();
      _images[path] = frame.image;
    }
    _loaded = true;
  }
}
