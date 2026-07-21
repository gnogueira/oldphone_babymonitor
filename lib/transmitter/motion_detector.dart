import 'dart:typed_data';

class MotionDetector {
  final double changedPixelFraction; // fraction of pixels that must change
  final int pixelDelta; // per-pixel intensity change threshold
  Uint8List? _prev;
  MotionDetector({required this.changedPixelFraction, required this.pixelDelta});

  bool process(Uint8List frame) {
    final prev = _prev;
    _prev = frame;
    if (prev == null || prev.length != frame.length) return false;
    var changed = 0;
    for (var i = 0; i < frame.length; i++) {
      if ((frame[i] - prev[i]).abs() >= pixelDelta) changed++;
    }
    return changed / frame.length >= changedPixelFraction;
  }
}
